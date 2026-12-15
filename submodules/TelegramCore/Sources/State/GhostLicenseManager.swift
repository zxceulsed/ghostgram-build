import Foundation
import UIKit
import CryptoKit
import SwiftSignalKit

public enum GhostLicenseError: Error, Equatable {
    case invalidKeyFormat
    case invalidOrRevoked
    case expired
    case deviceLimitReached
    case signatureInvalid
    case clockRollbackDetected
    case outdatedBuild(minBuild: Int32)
    case integrityCompromised
    case networkUnavailable
    case cryptoFailure
}

public struct GhostLicenseLeasePayload: Codable, Equatable {
    public let v: Int
    public let leaseId: String
    public let keyMask: String
    public let deviceId: String
    public let nonce: String
    public let plan: String
    public let status: String
    public let issuedAt: Int64
    public let expiresAt: Int64
    public let offlineGraceUntil: Int64
    public let featuresMask: UInt64
    public let minBuild: Int32

    enum CodingKeys: String, CodingKey {
        case v
        case leaseId = "lease_id"
        case keyMask = "key_mask"
        case deviceId = "device_id"
        case nonce
        case plan
        case status
        case issuedAt = "issued_at"
        case expiresAt = "expires_at"
        case offlineGraceUntil = "offline_grace_until"
        case featuresMask = "features_mask"
        case minBuild = "min_build"
    }
}

public struct GhostSignedEnvelope: Codable, Equatable {
    public let payloadB64: String
    public let signatureB64: String

    enum CodingKeys: String, CodingKey {
        case payloadB64 = "payload_b64"
        case signatureB64 = "signature_b64"
    }
}

private struct SealedLicenseVault: Codable {
    var envelope: GhostSignedEnvelope
    var anchorServerTime: Int64
    var anchorUptime: Int64
    var anchorBootId: String
    var lastSeenBootId: String
    var maxObservedUnixTime: Int64
    var offlineBootChanges: Int
    var lastOnlineRefreshTime: Int64
}

public enum GhostLicenseLockReason: Equatable {
    case notActivated
    case expired(keyMask: String?)
    case revoked
    case offlineGraceExceeded
    case clockTampered
    case outdatedBuild(minBuild: Int32)
    case integrityCompromised
}

public enum GhostLicenseState: Equatable {
    case unlocked(keyMask: String, plan: String, expiresAt: Int64, isOfflineGrace: Bool, featuresMask: UInt64)
    case locked(reason: GhostLicenseLockReason)
}

public final class GhostLicenseManager {
    public static let shared = GhostLicenseManager()

    public struct FeatureBits {
        public static let privacyGhost: UInt64       = 1 << 0
        public static let antiDelete: UInt64         = 1 << 1
        public static let bypassCopy: UInt64         = 1 << 2
        public static let giftWardrobe: UInt64       = 1 << 3
        public static let customStars: UInt64        = 1 << 4
        public static let channelSubscribers: UInt64 = 1 << 5
        public static let visualGiftSending: UInt64  = 1 << 6
        public static let customStatus: UInt64       = 1 << 7
        public static let allFeatures: UInt64        = 0xFF
    }

    private static let obfuscatedEd25519PubKey: [UInt8] = [
        0x36, 0x51, 0x61, 0x40, 0x47, 0x27, 0x5F, 0x76, 0xED, 0x17, 0x70, 0xEF, 0xCA, 0xA1, 0x4C, 0x18,
        0x99, 0x45, 0x5A, 0xBC, 0x5B, 0x92, 0x19, 0x37, 0x09, 0xD1, 0xD3, 0x85, 0xA3, 0xC9, 0xCF, 0x3C
    ]
    private static let obfuscationKey: [UInt8] = [0xA5, 0x5A, 0xC3, 0x3C, 0x96, 0x69, 0xF0, 0x0F]

    public static let salesBotURL = URL(string: "https://cevlxdgram.duckdns.org/bot")!
    private static let apiBaseURLString = "https://cevlxdgram.duckdns.org/v1"

    private static let vaultAccount = "vault.sealed.v1"
    private static let masterKeyAccount = "vault.master.v1"
    private static let clockSkewToleranceSec: Int64 = 300
    private static let maxOfflineReboots: Int = 2
    private static let refreshIntervalSec: Int64 = 900

    private let lock = NSLock()
    private var currentState: GhostLicenseState = .locked(reason: .notActivated)
    private let statePromise = ValuePromise<GhostLicenseState>(.locked(reason: .notActivated), ignoreRepeated: true)
    private var isRefreshing = false

    private let urlSession: URLSession
    private let baseURL: URL
    private let currentBuildNumber: Int32

    private init() {
        let pinDelegate = GhostPinnedSessionDelegate(pinnedSPKIHashesBase64: [
            "Ois5nZ9AIw2Ykw1PPzaB6GKOSA86p1pdtuvETXSOl/U=",
            "EY3DD185CjtLpDxEjpMui3IBnk6rWxiSAzG2gfjOynQ="
        ])
        let config = URLSessionConfiguration.ephemeral
        config.connectionProxyDictionary = [:]
        config.tlsMinimumSupportedProtocolVersion = .TLSv13
        config.timeoutIntervalForRequest = 12.0
        config.timeoutIntervalForResource = 20.0
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil

        self.urlSession = URLSession(configuration: config, delegate: pinDelegate, delegateQueue: nil)
        self.baseURL = URL(string: Self.apiBaseURLString)!
        self.currentBuildNumber = (Bundle.main.infoDictionary?["CFBundleVersion"] as? String).flatMap(Int32.init) ?? 1
    }

    public var shortDeviceCode: String {
        guard let identity = try? GhostDeviceIdentity() else { return "UNKNOWN" }
        return String(identity.deviceIdHex.prefix(10)).uppercased()
    }

    public var state: GhostLicenseState {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.currentState
    }

    public var stateSignal: Signal<GhostLicenseState, NoError> {
        return self.statePromise.get()
    }

    @inline(__always)
    public var activeFeaturesMask: UInt64 {
        self.lock.lock()
        defer { self.lock.unlock() }
        if case let .unlocked(_, _, _, _, mask) = self.currentState {
            return mask
        }
        return 0
    }

    public func bootstrap() {
        guard GhostIntegrityGuard.enforceAndCheckClean() else {
            self.publishState(.locked(reason: .integrityCompromised))
            return
        }
        self.evaluateLocalVault(externalMTProtoTime: nil)
        self.refreshIfNeeded(force: false)
    }

    public func handleForegroundTransition() {
        guard GhostIntegrityGuard.enforceAndCheckClean() else {
            self.publishState(.locked(reason: .integrityCompromised))
            return
        }
        self.evaluateLocalVault(externalMTProtoTime: nil)
        self.refreshIfNeeded(force: false)
    }

    public func handleWillResignActive() {
        self.evaluateLocalVault(externalMTProtoTime: nil)
    }

    public func ingestMTProtoTime(_ mtprotoUnixTime: Int64) {
        guard mtprotoUnixTime > 1_700_000_000 else { return }
        self.evaluateLocalVault(externalMTProtoTime: mtprotoUnixTime)
    }

    public func activate(licenseKey rawKey: String, completion: @escaping (Result<GhostLicenseState, GhostLicenseError>) -> Void) {
        let normalizedKey = rawKey.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard normalizedKey.count >= 12 else {
            completion(.failure(.invalidKeyFormat))
            return
        }

        let osVersion = UIDevice.current.systemVersion
        let hwModel = Self.hardwareModelIdentifier()

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let identity = try GhostDeviceIdentity()
                let nonce = Self.generateNonce()
                let clientTs = Int64(Date().timeIntervalSince1970)
                let path = "/v1/license/activate"
                let devSig = try identity.signRequest(path: path, keyOrLeaseId: normalizedKey, nonce: nonce, timestamp: clientTs)

                let body: [String: Any] = [
                    "license_key": normalizedKey,
                    "device_id": identity.deviceIdHex,
                    "device_pubkey_b64": identity.devicePublicKeyX963.ghostBase64UrlEncoded(),
                    "client_nonce": nonce,
                    "client_ts": clientTs,
                    "app_build": self.currentBuildNumber,
                    "hw_model": hwModel,
                    "os_version": osVersion,
                    "device_sig_b64": devSig
                ]

                self.performSignedRequest(
                    endpoint: "license/activate",
                    body: body,
                    expectedNonce: nonce,
                    expectedDeviceId: identity.deviceIdHex
                ) { result in
                    DispatchQueue.main.async {
                        completion(result)
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    completion(.failure(.cryptoFailure))
                }
            }
        }
    }

    public func refreshIfNeeded(force: Bool) {
        DispatchQueue.global(qos: .utility).async {
            guard let identity = try? GhostDeviceIdentity(),
                  let vault = self.readSealedVault(deviceId: identity.deviceIdHex),
                  let payload = try? Self.verifyEnvelope(vault.envelope, expectedDeviceId: identity.deviceIdHex, expectedNonce: nil) else {
                return
            }

            let uptime = GhostMonotonicClock.continuousUptimeSeconds()
            let bootId = GhostMonotonicClock.bootSessionUUID()
            let approxNow: Int64
            if bootId == vault.anchorBootId && uptime >= vault.anchorUptime {
                approxNow = vault.anchorServerTime + (uptime - vault.anchorUptime)
            } else {
                approxNow = max(Int64(Date().timeIntervalSince1970), vault.maxObservedUnixTime)
            }

            let graceRemaining = payload.offlineGraceUntil - approxNow
            let sinceLastRefresh = approxNow - vault.lastOnlineRefreshTime
            let shouldRefresh = force
                || bootId != vault.anchorBootId
                || sinceLastRefresh >= Self.refreshIntervalSec
                || graceRemaining < 86_400

            guard shouldRefresh else { return }

            self.lock.lock()
            if self.isRefreshing {
                self.lock.unlock()
                return
            }
            self.isRefreshing = true
            self.lock.unlock()

            let nonce = Self.generateNonce()
            let clientTs = Int64(Date().timeIntervalSince1970)
            let path = "/v1/license/verify"
            guard let devSig = try? identity.signRequest(path: path, keyOrLeaseId: payload.leaseId, nonce: nonce, timestamp: clientTs) else {
                self.clearRefreshingFlag()
                return
            }

            let body: [String: Any] = [
                "lease_id": payload.leaseId,
                "device_id": identity.deviceIdHex,
                "client_nonce": nonce,
                "client_ts": clientTs,
                "app_build": self.currentBuildNumber,
                "device_sig_b64": devSig
            ]

            self.performSignedRequest(
                endpoint: "license/verify",
                body: body,
                expectedNonce: nonce,
                expectedDeviceId: identity.deviceIdHex
            ) { [weak self] _ in
                self?.clearRefreshingFlag()
            }
        }
    }

    @inline(__always)
    internal static func verifyEnvelope(
        _ envelope: GhostSignedEnvelope,
        expectedDeviceId: String,
        expectedNonce: String?,
        overridePublicKeyRaw: Data? = nil
    ) throws -> GhostLicenseLeasePayload {
        let rawPubKey = overridePublicKeyRaw ?? ghostRevealBytes(Self.obfuscatedEd25519PubKey, mask: Self.obfuscationKey)
        let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: rawPubKey)

        guard let signatureData = Data(ghostBase64UrlEncoded: envelope.signatureB64),
              let payloadData = Data(ghostBase64UrlEncoded: envelope.payloadB64) else {
            throw GhostLicenseError.signatureInvalid
        }

        let signingInput = Data(("GG-LEASE-v1." + envelope.payloadB64).utf8)
        guard publicKey.isValidSignature(signatureData, for: signingInput) else {
            throw GhostLicenseError.signatureInvalid
        }

        let payload = try JSONDecoder().decode(GhostLicenseLeasePayload.self, from: payloadData)
        guard payload.v == 1, payload.deviceId == expectedDeviceId else {
            throw GhostLicenseError.signatureInvalid
        }
        if let expectedNonce, payload.nonce != expectedNonce {
            throw GhostLicenseError.signatureInvalid
        }
        return payload
    }

    private func evaluateLocalVault(externalMTProtoTime: Int64?) {
        guard let identity = try? GhostDeviceIdentity(),
              var vault = self.readSealedVault(deviceId: identity.deviceIdHex) else {
            self.publishState(.locked(reason: .notActivated))
            return
        }

        guard let lease = try? Self.verifyEnvelope(vault.envelope, expectedDeviceId: identity.deviceIdHex, expectedNonce: nil) else {
            GhostKeychain.delete(account: Self.vaultAccount)
            self.publishState(.locked(reason: .notActivated))
            return
        }

        if lease.minBuild > self.currentBuildNumber {
            self.publishState(.locked(reason: .outdatedBuild(minBuild: lease.minBuild)))
            return
        }
        if lease.status == "revoked" {
            GhostKeychain.delete(account: Self.vaultAccount)
            self.publishState(.locked(reason: .revoked))
            return
        }
        if lease.status != "active" {
            self.publishState(.locked(reason: .expired(keyMask: lease.keyMask)))
            return
        }

        let wallNow = Int64(Date().timeIntervalSince1970)
        let uptimeNow = GhostMonotonicClock.continuousUptimeSeconds()
        let bootNow = GhostMonotonicClock.bootSessionUUID()

        var trustedNow: Int64
        if bootNow == vault.anchorBootId && uptimeNow >= vault.anchorUptime {
            trustedNow = vault.anchorServerTime + (uptimeNow - vault.anchorUptime)
        } else {
            if bootNow != vault.lastSeenBootId {
                vault.lastSeenBootId = bootNow
                vault.offlineBootChanges += 1
                vault.maxObservedUnixTime += 1_800
            }
            trustedNow = max(wallNow, vault.maxObservedUnixTime)
        }

        if let mtproto = externalMTProtoTime {
            trustedNow = max(trustedNow, mtproto)
        }

        let effectiveReference = max(vault.maxObservedUnixTime, externalMTProtoTime ?? 0)
        if wallNow + Self.clockSkewToleranceSec < effectiveReference {
            vault.maxObservedUnixTime = max(vault.maxObservedUnixTime, trustedNow)
            self.writeSealedVault(vault, deviceId: identity.deviceIdHex)
            self.publishState(.locked(reason: .clockTampered))
            return
        }

        vault.maxObservedUnixTime = max(vault.maxObservedUnixTime, max(wallNow, trustedNow))
        self.writeSealedVault(vault, deviceId: identity.deviceIdHex)

        if vault.offlineBootChanges > Self.maxOfflineReboots {
            self.publishState(.locked(reason: .offlineGraceExceeded))
            return
        }
        if trustedNow >= lease.expiresAt {
            self.publishState(.locked(reason: .expired(keyMask: lease.keyMask)))
            return
        }
        if trustedNow >= lease.offlineGraceUntil {
            self.publishState(.locked(reason: .offlineGraceExceeded))
            return
        }

        let isOfflineGrace = (trustedNow - vault.lastOnlineRefreshTime) > Self.refreshIntervalSec
        self.publishState(.unlocked(
            keyMask: lease.keyMask,
            plan: lease.plan,
            expiresAt: lease.expiresAt,
            isOfflineGrace: isOfflineGrace,
            featuresMask: lease.featuresMask
        ))
    }

    private func performSignedRequest(
        endpoint: String,
        body: [String: Any],
        expectedNonce: String,
        expectedDeviceId: String,
        completion: @escaping (Result<GhostLicenseState, GhostLicenseError>) -> Void
    ) {
        var request = URLRequest(url: self.baseURL.appendingPathComponent(endpoint))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])

        let task = self.urlSession.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }
            if error != nil {
                completion(.failure(.networkUnavailable))
                return
            }
            guard let http = response as? HTTPURLResponse, let data else {
                completion(.failure(.networkUnavailable))
                return
            }

            if http.statusCode == 409 {
                completion(.failure(.deviceLimitReached))
                return
            } else if http.statusCode == 403 {
                GhostKeychain.delete(account: Self.vaultAccount)
                self.publishState(.locked(reason: .revoked))
                completion(.failure(.invalidOrRevoked))
                return
            } else if http.statusCode != 200 {
                completion(.failure(.networkUnavailable))
                return
            }

            do {
                let envelope = try JSONDecoder().decode(GhostSignedEnvelope.self, from: data)
                let lease = try Self.verifyEnvelope(envelope, expectedDeviceId: expectedDeviceId, expectedNonce: expectedNonce)

                let bootNow = GhostMonotonicClock.bootSessionUUID()
                let uptimeNow = GhostMonotonicClock.continuousUptimeSeconds()
                let newVault = SealedLicenseVault(
                    envelope: envelope,
                    anchorServerTime: lease.issuedAt,
                    anchorUptime: uptimeNow,
                    anchorBootId: bootNow,
                    lastSeenBootId: bootNow,
                    maxObservedUnixTime: lease.issuedAt,
                    offlineBootChanges: 0,
                    lastOnlineRefreshTime: lease.issuedAt
                )
                self.writeSealedVault(newVault, deviceId: expectedDeviceId)
                self.evaluateLocalVault(externalMTProtoTime: nil)

                let updated = self.state
                if case .unlocked = updated {
                    completion(.success(updated))
                } else if lease.status == "expired" {
                    completion(.failure(.expired))
                } else {
                    completion(.failure(.invalidOrRevoked))
                }
            } catch {
                completion(.failure(.signatureInvalid))
            }
        }
        task.resume()
    }

    private func deriveVaultSymmetricKey(deviceId: String) -> SymmetricKey {
        let master: Data
        if let existing = GhostKeychain.read(account: Self.masterKeyAccount), existing.count == 32 {
            master = existing
        } else {
            var randomBytes = [UInt8](repeating: 0, count: 32)
            _ = SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes)
            let created = Data(randomBytes)
            _ = GhostKeychain.write(created, account: Self.masterKeyAccount)
            master = created
        }
        return HKDF<SHA256>.deriveKey(
            inputKeyMaterial: SymmetricKey(data: master),
            salt: Data(deviceId.utf8),
            info: Data("GG-VAULT-AESGCM-v1".utf8),
            outputByteCount: 32
        )
    }

    private func readSealedVault(deviceId: String) -> SealedLicenseVault? {
        guard let combined = GhostKeychain.read(account: Self.vaultAccount),
              let box = try? AES.GCM.SealedBox(combined: combined) else {
            return nil
        }
        let key = self.deriveVaultSymmetricKey(deviceId: deviceId)
        guard let plaintext = try? AES.GCM.open(box, using: key, authenticating: Data(deviceId.utf8)) else {
            return nil
        }
        return try? JSONDecoder().decode(SealedLicenseVault.self, from: plaintext)
    }

    private func writeSealedVault(_ vault: SealedLicenseVault, deviceId: String) {
        guard let plaintext = try? JSONEncoder().encode(vault) else { return }
        let key = self.deriveVaultSymmetricKey(deviceId: deviceId)
        guard let sealed = try? AES.GCM.seal(plaintext, using: key, authenticating: Data(deviceId.utf8)),
              let combined = sealed.combined else {
            return
        }
        _ = GhostKeychain.write(combined, account: Self.vaultAccount)
    }

    private func publishState(_ newState: GhostLicenseState) {
        self.lock.lock()
        let changed = (self.currentState != newState)
        self.currentState = newState
        self.lock.unlock()
        if changed {
            self.statePromise.set(newState)
        }
    }

    private func clearRefreshingFlag() {
        self.lock.lock()
        self.isRefreshing = false
        self.lock.unlock()
    }

    private static func generateNonce() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).ghostBase64UrlEncoded()
    }

    private static func hardwareModelIdentifier() -> String {
        var systemInfo = utsname()
        _ = uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        return mirror.children.reduce(into: "") { result, element in
            guard let value = element.value as? Int8, value != 0 else { return }
            result.append(Character(UnicodeScalar(UInt8(value))))
        }
    }
}
