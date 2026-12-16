import Foundation
import XCTest
import CryptoKit
import Postbox
import SwiftSignalKit
@testable import TelegramCore

final class GhostLicenseTests: XCTestCase {
    private func makeSignedEnvelope(
        privateKey: Curve25519.Signing.PrivateKey,
        deviceId: String,
        nonce: String,
        status: String = "active",
        featuresMask: UInt64 = GhostLicenseManager.FeatureBits.allFeatures
    ) throws -> GhostSignedEnvelope {
        let now = Int64(Date().timeIntervalSince1970)
        let payload = GhostLicenseLeasePayload(
            v: 1,
            leaseId: UUID().uuidString.lowercased(),
            keyMask: "GG-****-****-****-9F2A",
            deviceId: deviceId,
            nonce: nonce,
            plan: "30d",
            status: status,
            issuedAt: now,
            expiresAt: now + 30 * 86_400,
            offlineGraceUntil: now + 2 * 86_400,
            featuresMask: featuresMask,
            minBuild: 1
        )
        let encoder = JSONEncoder()
        let payloadData = try encoder.encode(payload)
        let payloadB64 = payloadData.ghostBase64UrlEncoded()
        let signingInput = Data(("GG-LEASE-v1." + payloadB64).utf8)
        let signature = try privateKey.signature(for: signingInput)
        return GhostSignedEnvelope(
            payloadB64: payloadB64,
            signatureB64: signature.ghostBase64UrlEncoded()
        )
    }

    func testValidEd25519EnvelopeVerification() throws {
        let privKey = Curve25519.Signing.PrivateKey()
        let pubKeyRaw = privKey.publicKey.rawRepresentation
        let deviceId = String(repeating: "a", count: 64)
        let nonce = "test-nonce-123456"

        let envelope = try self.makeSignedEnvelope(
            privateKey: privKey,
            deviceId: deviceId,
            nonce: nonce,
            featuresMask: GhostLicenseManager.FeatureBits.allFeatures
        )

        let verified = try GhostLicenseManager.verifyEnvelope(
            envelope,
            expectedDeviceId: deviceId,
            expectedNonce: nonce,
            overridePublicKeyRaw: pubKeyRaw
        )
        XCTAssertEqual(verified.deviceId, deviceId)
        XCTAssertEqual(verified.nonce, nonce)
        XCTAssertEqual(verified.status, "active")
        XCTAssertEqual(verified.featuresMask, GhostLicenseManager.FeatureBits.allFeatures)
    }

    func testTamperedPayloadWrongNonceAndWrongDeviceRejected() throws {
        let privKey = Curve25519.Signing.PrivateKey()
        let pubKeyRaw = privKey.publicKey.rawRepresentation
        let deviceId = String(repeating: "b", count: 64)
        let nonce = "nonce-valid-1234"

        let envelope = try self.makeSignedEnvelope(
            privateKey: privKey,
            deviceId: deviceId,
            nonce: nonce
        )

        // 1. Modify 1 character in payload_b64
        var tamperedChars = Array(envelope.payloadB64)
        let lastIdx = tamperedChars.count - 1
        tamperedChars[lastIdx] = (tamperedChars[lastIdx] == "A") ? "B" : "A"
        let tamperedEnvelope = GhostSignedEnvelope(
            payloadB64: String(tamperedChars),
            signatureB64: envelope.signatureB64
        )
        XCTAssertThrowsError(
            try GhostLicenseManager.verifyEnvelope(
                tamperedEnvelope,
                expectedDeviceId: deviceId,
                expectedNonce: nonce,
                overridePublicKeyRaw: pubKeyRaw
            )
        ) { error in
            XCTAssertEqual(error as? GhostLicenseError, .signatureInvalid)
        }

        // 2. Wrong nonce
        XCTAssertThrowsError(
            try GhostLicenseManager.verifyEnvelope(
                envelope,
                expectedDeviceId: deviceId,
                expectedNonce: "wrong-nonce",
                overridePublicKeyRaw: pubKeyRaw
            )
        ) { error in
            XCTAssertEqual(error as? GhostLicenseError, .signatureInvalid)
        }

        // 3. Wrong device_id
        XCTAssertThrowsError(
            try GhostLicenseManager.verifyEnvelope(
                envelope,
                expectedDeviceId: String(repeating: "c", count: 64),
                expectedNonce: nonce,
                overridePublicKeyRaw: pubKeyRaw
            )
        ) { error in
            XCTAssertEqual(error as? GhostLicenseError, .signatureInvalid)
        }
    }

    func testFeatureMaskResetsAllModFlagsAndVisualGiftsWhenZero() {
        let enabledState = CustomLauncherSettingsState(
            hideOnlineStatus: true,
            dontMarkRead: true,
            hideTypingStatus: true,
            anonymousStories: true,
            antiDeleteMessages: true,
            bypassCopyProtection: true,
            showSecondsInTimestamps: true,
            customStatusEnabled: true,
            customStatusText: "vip",
            giftWardrobeEnabled: true,
            giftWardrobeHideRealGifts: true,
            channelSubscribersOverrides: ["@test": "999K"],
            customStarsBalanceEnabled: true,
            customStarsBalance: 500000,
            customStarRatingEnabled: true,
            customStarRatingLevel: 99,
            customStarRatingStars: 999999,
            visualGiftSending: true,
            customPremiumEnabled: true
        )

        let maskedZero = enabledState.masked(by: 0)
        XCTAssertFalse(maskedZero.hideOnlineStatus)
        XCTAssertFalse(maskedZero.dontMarkRead)
        XCTAssertFalse(maskedZero.hideTypingStatus)
        XCTAssertFalse(maskedZero.anonymousStories)
        XCTAssertFalse(maskedZero.antiDeleteMessages)
        XCTAssertFalse(maskedZero.bypassCopyProtection)
        XCTAssertFalse(maskedZero.showSecondsInTimestamps)
        XCTAssertFalse(maskedZero.customStatusEnabled)
        XCTAssertFalse(maskedZero.giftWardrobeEnabled)
        XCTAssertFalse(maskedZero.giftWardrobeHideRealGifts)
        XCTAssertTrue(maskedZero.channelSubscribersOverrides.isEmpty)
        XCTAssertFalse(maskedZero.customStarsBalanceEnabled)
        XCTAssertFalse(maskedZero.customStarRatingEnabled)
        XCTAssertFalse(maskedZero.visualGiftSending)
        XCTAssertFalse(maskedZero.customPremiumEnabled)

        let unmasked = enabledState.masked(by: GhostLicenseManager.FeatureBits.allFeatures)
        XCTAssertEqual(unmasked, enabledState)

        // When unactivated (activeFeaturesMask == 0), VisualSentGiftStorage and GiftWardrobeStorage return empty
        let peerId = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(4242))
        XCTAssertTrue(VisualSentGiftStorage.shared.items(for: peerId).isEmpty)
        XCTAssertTrue(GiftWardrobeStorage.shared.items(for: peerId).isEmpty)
        XCTAssertFalse(GiftWardrobeStorage.shared.hasItems(for: peerId))

        let semaphore = DispatchSemaphore(value: 0)
        var emittedEmpty = false
        let disposable = (VisualSentGiftStorage.shared.signal |> take(1)).start(next: { dict in
            emittedEmpty = dict.isEmpty
            semaphore.signal()
        })
        _ = semaphore.wait(timeout: .now() + 2.0)
        disposable.dispose()
        XCTAssertTrue(emittedEmpty)
    }

    func testMonotonicClockAndBootSession() {
        let uptime = GhostMonotonicClock.continuousUptimeSeconds()
        XCTAssertGreaterThan(uptime, 0)
        let bootUUID = GhostMonotonicClock.bootSessionUUID()
        XCTAssertFalse(bootUUID.isEmpty)
    }

    func testDynamicStarRatingProgression() {
        let r0 = CustomLauncherSettings.starRating(fromTotalStars: 0)
        XCTAssertEqual(r0.level, 0)
        XCTAssertEqual(r0.currentLevelStars, 0)
        XCTAssertEqual(r0.nextLevelStars, 50)

        let r1 = CustomLauncherSettings.starRating(fromTotalStars: 50)
        XCTAssertEqual(r1.level, 1)
        XCTAssertEqual(r1.currentLevelStars, 50)
        XCTAssertEqual(r1.nextLevelStars, 150)

        let r10 = CustomLauncherSettings.starRating(fromTotalStars: 11500)
        XCTAssertEqual(r10.level, 10)
        XCTAssertEqual(r10.currentLevelStars, 11000)
        XCTAssertEqual(r10.nextLevelStars, 15000)
    }
}
