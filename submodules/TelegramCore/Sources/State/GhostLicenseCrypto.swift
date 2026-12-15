import Foundation
import CryptoKit
import Security
import Darwin
import MachO

@inline(__always)
internal func ghostRevealBytes(_ encoded: [UInt8], mask: [UInt8]) -> Data {
    var out = [UInt8](repeating: 0, count: encoded.count)
    for i in 0 ..< encoded.count {
        out[i] = encoded[i] ^ mask[i % mask.count]
    }
    return Data(out)
}

@inline(__always)
internal func ghostRevealString(_ encoded: [UInt8], mask: [UInt8]) -> String {
    return String(decoding: ghostRevealBytes(encoded, mask: mask), as: UTF8.self)
}

public enum GhostIntegrityGuard {
    @inline(__always)
    public static func enforceAndCheckClean() -> Bool {
        #if DEBUG || targetEnvironment(simulator)
        return true
        #else
        // 1. PT_DENY_ATTACH (31)
        let ptraceName = ghostRevealString([0x22, 0x26, 0x20, 0x33, 0x31, 0x37], mask: [0x52]) // "ptrace"
        if let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2),
           let sym = dlsym(rtldDefault, ptraceName) {
            typealias PtraceFn = @convention(c) (CInt, pid_t, UnsafeMutablePointer<CChar>?, CInt) -> CInt
            let fn = unsafeBitCast(sym, to: PtraceFn.self)
            _ = fn(31, 0, nil, 0)
        }

        // 2. Проверка P_TRACED через sysctl
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        if sysctl(&mib, 4, &info, &size, nil, 0) == 0 {
            if (info.kp_proc.p_flag & P_TRACED) != 0 {
                return false
            }
        }

        // 3. Проверка инжектированных MITM/debug библиотек (не затрагивает SideloadSpoofer)
        let forbiddenTokens = [
            ghostRevealString([0x34, 0x20, 0x3b, 0x36, 0x33], mask: [0x52]),                         // "frida"
            ghostRevealString([0x21, 0x21, 0x3e, 0x39, 0x3b, 0x3e, 0x3e, 0x21, 0x25], mask: [0x52]), // "sslkillsw"
            ghostRevealString([0x31, 0x2b, 0x31, 0x20, 0x3b, 0x22, 0x26], mask: [0x52])              // "cycript"
        ]
        let imageCount = _dyld_image_count()
        for i in 0 ..< imageCount {
            guard let cName = _dyld_get_image_name(i) else { continue }
            let lower = String(cString: cName).lowercased()
            for token in forbiddenTokens where lower.contains(token) {
                return false
            }
        }
        return true
        #endif
    }
}

public enum GhostMonotonicClock {
    public static func continuousUptimeSeconds() -> Int64 {
        var info = mach_timebase_info_data_t()
        _ = mach_timebase_info(&info)
        let ticks = mach_continuous_time()
        let denom = UInt64(max(info.denom, 1))
        let numer = UInt64(info.numer)
        let nanos = (ticks / denom) * numer + ((ticks % denom) * numer) / denom
        return Int64(nanos / 1_000_000_000)
    }

    public static func bootSessionUUID() -> String {
        var size: Int = 0
        guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 0 else {
            return "fallback-boot"
        }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("kern.bootsessionuuid", &buffer, &size, nil, 0) == 0 else {
            return "fallback-boot"
        }
        if let nulIndex = buffer.firstIndex(of: 0) {
            return String(decoding: buffer[..<nulIndex].map { UInt8(bitPattern: $0) }, as: UTF8.self)
        }
        return String(decoding: buffer.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}

internal enum GhostKeychain {
    private static let service = "com.ghostgram.lic.v1"

    static func read(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: false,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }
        return data
    }

    @discardableResult
    static func write(_ data: Data, account: String) -> Bool {
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: false
        ]
        let updateStatus = SecItemUpdate(
            baseQuery as CFDictionary,
            [kSecValueData as String: data] as CFDictionary
        )
        if updateStatus == errSecSuccess {
            return true
        }
        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: false
        ]
        _ = SecItemDelete(query as CFDictionary)
    }
}

internal final class GhostDeviceIdentity {
    private static let seTag = Data("com.ghostgram.device.pop.v1".utf8)
    private static let swFallbackAccount = "device.pop.sw.v1"

    let devicePublicKeyX963: Data
    let deviceIdHex: String
    private let signClosure: (Data) throws -> Data

    init() throws {
        if let (pub, seKey) = Self.loadOrCreateSecureEnclaveKey() {
            self.devicePublicKeyX963 = pub
            self.deviceIdHex = SHA256.hash(data: pub).map { String(format: "%02x", $0) }.joined()
            self.signClosure = { message in
                var error: Unmanaged<CFError>?
                guard let sig = SecKeyCreateSignature(
                    seKey,
                    .ecdsaSignatureMessageX962SHA256,
                    message as CFData,
                    &error
                ) as Data? else {
                    if let retained = error?.takeRetainedValue() {
                        throw retained as Error
                    }
                    throw GhostLicenseError.cryptoFailure
                }
                return sig
            }
        } else {
            let privateKey: P256.Signing.PrivateKey
            if let existing = GhostKeychain.read(account: Self.swFallbackAccount),
               let loaded = try? P256.Signing.PrivateKey(rawRepresentation: existing) {
                privateKey = loaded
            } else {
                let created = P256.Signing.PrivateKey()
                _ = GhostKeychain.write(created.rawRepresentation, account: Self.swFallbackAccount)
                privateKey = created
            }
            let pub = privateKey.publicKey.x963Representation
            self.devicePublicKeyX963 = pub
            self.deviceIdHex = SHA256.hash(data: pub).map { String(format: "%02x", $0) }.joined()
            self.signClosure = { message in
                return try privateKey.signature(for: message).derRepresentation
            }
        }
    }

    func signRequest(path: String, keyOrLeaseId: String, nonce: String, timestamp: Int64) throws -> String {
        let canonical = "GG-REQ-v1|\(path)|\(keyOrLeaseId)|\(self.deviceIdHex)|\(nonce)|\(timestamp)"
        let sig = try self.signClosure(Data(canonical.utf8))
        return sig.ghostBase64UrlEncoded()
    }

    private static func loadOrCreateSecureEnclaveKey() -> (Data, SecKey)? {
        #if targetEnvironment(simulator)
        return nil
        #else
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: Self.seTag,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecReturnRef as String: true
        ]
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
           let cfItem = item,
           CFGetTypeID(cfItem) == SecKeyGetTypeID() {
            let privKey = unsafeBitCast(cfItem, to: SecKey.self)
            if let pubKey = SecKeyCopyPublicKey(privKey),
               let pubData = SecKeyCopyExternalRepresentation(pubKey, nil) as Data? {
                return (pubData, privKey)
            }
        }

        guard let access = SecAccessControlCreateWithFlags(
            kCFAllocatorDefault,
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            .privateKeyUsage,
            nil
        ) else {
            return nil
        }
        let attrs: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecPrivateKeyAttrs as String: [
                kSecAttrIsPermanent as String: true,
                kSecAttrApplicationTag as String: Self.seTag,
                kSecAttrAccessControl as String: access
            ]
        ]
        guard let privKey = SecKeyCreateRandomKey(attrs as CFDictionary, nil),
              let pubKey = SecKeyCopyPublicKey(privKey),
              let pubData = SecKeyCopyExternalRepresentation(pubKey, nil) as Data? else {
            return nil
        }
        return (pubData, privKey)
        #endif
    }
}

internal final class GhostPinnedSessionDelegate: NSObject, URLSessionDelegate {
    private let pinnedSPKIHashes: Set<String>

    private static let ecP256SPKIHeader = Data([
        0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01,
        0x06, 0x08, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00
    ])
    private static let rsa2048SPKIHeader = Data([
        0x30, 0x82, 0x01, 0x22, 0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7,
        0x0D, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x0F, 0x00
    ])

    init(pinnedSPKIHashesBase64: Set<String>) {
        self.pinnedSPKIHashes = pinnedSPKIHashesBase64
        super.init()
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = challenge.protectionSpace.serverTrust else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        var trustError: CFError?
        guard SecTrustEvaluateWithError(serverTrust, &trustError) else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        guard let chain = SecTrustCopyCertificateChain(serverTrust) as? [SecCertificate] else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        for cert in chain {
            guard let pubKey = SecCertificateCopyKey(cert),
                  let rawKey = SecKeyCopyExternalRepresentation(pubKey, nil) as Data?,
                  let attrs = SecKeyCopyAttributes(pubKey) as? [CFString: Any],
                  let keyType = attrs[kSecAttrKeyType] as? String,
                  let keySize = attrs[kSecAttrKeySizeInBits] as? Int else {
                continue
            }

            var spkiData = Data()
            if keyType == (kSecAttrKeyTypeECSECPrimeRandom as String) && keySize == 256 {
                spkiData.append(Self.ecP256SPKIHeader)
            } else if keyType == (kSecAttrKeyTypeRSA as String) && keySize == 2048 {
                spkiData.append(Self.rsa2048SPKIHeader)
            } else {
                continue
            }
            spkiData.append(rawKey)

            let hashB64 = Data(SHA256.hash(data: spkiData)).base64EncodedString()
            if self.pinnedSPKIHashes.contains(hashB64) {
                completionHandler(.useCredential, URLCredential(trust: serverTrust))
                return
            }
        }

        completionHandler(.cancelAuthenticationChallenge, nil)
    }
}

internal extension Data {
    init?(ghostBase64UrlEncoded input: String) {
        var b64 = input
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let pad = (4 - (b64.count % 4)) % 4
        if pad > 0 {
            b64.append(String(repeating: "=", count: pad))
        }
        self.init(base64Encoded: b64)
    }

    func ghostBase64UrlEncoded() -> String {
        return self.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
