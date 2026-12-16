import Foundation
import Postbox
import SwiftSignalKit

public struct GhostPersonalChannelOverride: Equatable, Codable {
    public let channelPeerId: Int64
    public let accessHash: Int64?
    public let username: String?
    public let title: String

    public init(channelPeerId: Int64, accessHash: Int64?, username: String?, title: String) {
        self.channelPeerId = channelPeerId
        self.accessHash = accessHash
        self.username = username
        self.title = title
    }
}

public struct GhostLocalStarTransaction: Equatable, Codable {
    public enum Kind: String, Codable {
        case gift
        case reaction
        case starGift
    }

    public let id: String
    public let peerId: Int64
    public let count: Int64
    public let date: Int32
    public let kind: Kind
    public let title: String?
    public let messageId: Int32?

    public init(
        id: String = UUID().uuidString,
        peerId: Int64,
        count: Int64,
        date: Int32 = Int32(Date().timeIntervalSince1970),
        kind: Kind,
        title: String? = nil,
        messageId: Int32? = nil
    ) {
        self.id = id
        self.peerId = peerId
        self.count = count
        self.date = date
        self.kind = kind
        self.title = title
        self.messageId = messageId
    }
}

public struct GhostLocalStarReaction: Equatable, Codable {
    public var count: Int32
    public var isAnonymous: Bool
    public var senderPeerId: Int64?

    public init(count: Int32, isAnonymous: Bool, senderPeerId: Int64?) {
        self.count = count
        self.isAnonymous = isAnonymous
        self.senderPeerId = senderPeerId
    }
}

public struct GhostSavedCustomEmojiEntity: Equatable, Codable {
    public let lowerBound: Int
    public let upperBound: Int
    public let fileId: Int64

    public init(lowerBound: Int, upperBound: Int, fileId: Int64) {
        self.lowerBound = lowerBound
        self.upperBound = upperBound
        self.fileId = fileId
    }
}

public struct GhostCodablePeerColor: Equatable, Codable {
    public let presetRaw: Int32?
    public let collectible: PeerCollectibleColor?

    public init(peerColor: PeerColor) {
        switch peerColor {
        case let .preset(color):
            self.presetRaw = color.rawValue
            self.collectible = nil
        case let .collectible(collectible):
            self.presetRaw = nil
            self.collectible = collectible
        }
    }

    public var peerColor: PeerColor? {
        if let presetRaw = self.presetRaw {
            return .preset(PeerNameColor(rawValue: presetRaw))
        }
        if let collectible = self.collectible {
            return .collectible(collectible)
        }
        return nil
    }
}

public struct GhostPremiumAccountOverlay: Equatable, Codable {
    public var hasEmojiStatusOverride: Bool
    public var emojiStatus: PeerEmojiStatus?
    public var hasNameColorOverride: Bool
    public var nameColor: GhostCodablePeerColor?
    public var hasBackgroundEmojiOverride: Bool
    public var backgroundEmojiId: Int64?
    public var hasProfileColorOverride: Bool
    public var profileColorRaw: Int32?
    public var hasProfileBackgroundEmojiOverride: Bool
    public var profileBackgroundEmojiId: Int64?

    public init(
        hasEmojiStatusOverride: Bool = false,
        emojiStatus: PeerEmojiStatus? = nil,
        hasNameColorOverride: Bool = false,
        nameColor: GhostCodablePeerColor? = nil,
        hasBackgroundEmojiOverride: Bool = false,
        backgroundEmojiId: Int64? = nil,
        hasProfileColorOverride: Bool = false,
        profileColorRaw: Int32? = nil,
        hasProfileBackgroundEmojiOverride: Bool = false,
        profileBackgroundEmojiId: Int64? = nil
    ) {
        self.hasEmojiStatusOverride = hasEmojiStatusOverride
        self.emojiStatus = emojiStatus
        self.hasNameColorOverride = hasNameColorOverride
        self.nameColor = nameColor
        self.hasBackgroundEmojiOverride = hasBackgroundEmojiOverride
        self.backgroundEmojiId = backgroundEmojiId
        self.hasProfileColorOverride = hasProfileColorOverride
        self.profileColorRaw = profileColorRaw
        self.hasProfileBackgroundEmojiOverride = hasProfileBackgroundEmojiOverride
        self.profileBackgroundEmojiId = profileBackgroundEmojiId
    }
}

public struct GhostRealUserSnapshot: Equatable, Codable {
    public var isPremium: Bool
    public var emojiStatus: PeerEmojiStatus?
    public var nameColor: GhostCodablePeerColor?
    public var backgroundEmojiId: Int64?
    public var profileColorRaw: Int32?
    public var profileBackgroundEmojiId: Int64?

    public init(user: TelegramUser) {
        self.isPremium = user.flags.contains(.isPremium)
        self.emojiStatus = user.emojiStatus
        self.nameColor = user.nameColor.map(GhostCodablePeerColor.init(peerColor:))
        self.backgroundEmojiId = user.backgroundEmojiId
        self.profileColorRaw = user.profileColor?.rawValue
        self.profileBackgroundEmojiId = user.profileBackgroundEmojiId
    }
}

public final class GhostAccountStore {
    public static let shared = GhostAccountStore()

    private enum Keys {
        static let personalChannelByAccount = "ghostAccountStore.personalChannel.v1"
        static let starsBalanceByAccount = "ghostAccountStore.starsBalance.v1"
        static let starsTransactionsByAccount = "ghostAccountStore.starsTransactions.v1"
        static let starRatingSpentByAccount = "ghostAccountStore.starRatingSpent.v1"
        static let starReactionsByAccount = "ghostAccountStore.starReactions.v1"
        static let customEmojiEntitiesByAccount = "ghostAccountStore.customEmojiEntities.v1"
        static let customEmojiReactionsByAccount = "ghostAccountStore.customEmojiReactions.v1"
        static let premiumOverlayByAccount = "ghostAccountStore.premiumOverlay.v1"
        static let realUserSnapshotByAccount = "ghostAccountStore.realUserSnapshot.v1"
    }

    private let lock = NSLock()

    private var personalChannelByAccount: [Int64: GhostPersonalChannelOverride]
    private var starsBalanceByAccount: [Int64: Int64]
    private var starsTransactionsByAccount: [Int64: [GhostLocalStarTransaction]]
    private var starRatingSpentByAccount: [Int64: Int64]
    private var starReactionsByAccount: [Int64: [String: GhostLocalStarReaction]]
    private var customEmojiEntitiesByAccount: [Int64: [String: [GhostSavedCustomEmojiEntity]]]
    private var customEmojiReactionsByAccount: [Int64: [String: [Int64]]]
    private var premiumOverlayByAccount: [Int64: GhostPremiumAccountOverlay]
    private var realUserSnapshotByAccount: [Int64: GhostRealUserSnapshot]

    private let personalChannelPromise: ValuePromise<[Int64: GhostPersonalChannelOverride]>
    private let starsBalancePromise: ValuePromise<[Int64: Int64]>
    private let starsTransactionsPromise: ValuePromise<[Int64: [GhostLocalStarTransaction]]>
    private let starRatingSpentPromise: ValuePromise<[Int64: Int64]>
    private let premiumOverlayPromise: ValuePromise<[Int64: GhostPremiumAccountOverlay]>

    private init() {
        let personalChannel: [Int64: GhostPersonalChannelOverride] = Self.load(forKey: Keys.personalChannelByAccount) ?? [:]
        let starsBalance: [Int64: Int64] = Self.load(forKey: Keys.starsBalanceByAccount) ?? [:]
        let starsTransactions: [Int64: [GhostLocalStarTransaction]] = Self.load(forKey: Keys.starsTransactionsByAccount) ?? [:]
        let starRatingSpent: [Int64: Int64] = Self.load(forKey: Keys.starRatingSpentByAccount) ?? [:]
        let starReactions: [Int64: [String: GhostLocalStarReaction]] = Self.load(forKey: Keys.starReactionsByAccount) ?? [:]
        let customEmojiEntities: [Int64: [String: [GhostSavedCustomEmojiEntity]]] = Self.load(forKey: Keys.customEmojiEntitiesByAccount) ?? [:]
        let customEmojiReactions: [Int64: [String: [Int64]]] = Self.load(forKey: Keys.customEmojiReactionsByAccount) ?? [:]
        let premiumOverlay: [Int64: GhostPremiumAccountOverlay] = Self.load(forKey: Keys.premiumOverlayByAccount) ?? [:]
        let realUserSnapshot: [Int64: GhostRealUserSnapshot] = Self.load(forKey: Keys.realUserSnapshotByAccount) ?? [:]

        self.personalChannelByAccount = personalChannel
        self.starsBalanceByAccount = starsBalance
        self.starsTransactionsByAccount = starsTransactions
        self.starRatingSpentByAccount = starRatingSpent
        self.starReactionsByAccount = starReactions
        self.customEmojiEntitiesByAccount = customEmojiEntities
        self.customEmojiReactionsByAccount = customEmojiReactions
        self.premiumOverlayByAccount = premiumOverlay
        self.realUserSnapshotByAccount = realUserSnapshot

        self.personalChannelPromise = ValuePromise(personalChannel, ignoreRepeated: true)
        self.starsBalancePromise = ValuePromise(starsBalance, ignoreRepeated: true)
        self.starsTransactionsPromise = ValuePromise(starsTransactions, ignoreRepeated: true)
        self.starRatingSpentPromise = ValuePromise(starRatingSpent, ignoreRepeated: true)
        self.premiumOverlayPromise = ValuePromise(premiumOverlay, ignoreRepeated: true)
    }

    private static func load<T: Decodable>(forKey key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else {
            return nil
        }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func save<T: Encodable>(_ value: T, forKey key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static func messageKey(_ messageId: MessageId) -> String {
        return "\(messageId.peerId.toInt64()):\(messageId.namespace):\(messageId.id)"
    }

    private func hasFeature(_ bit: UInt64) -> Bool {
        return (GhostLicenseManager.shared.activeFeaturesMask & bit) != 0
    }

    // MARK: - Personal Channel

    public func personalChannel(for accountPeerId: PeerId) -> GhostPersonalChannelOverride? {
        guard self.hasFeature(GhostLicenseManager.FeatureBits.channelSubscribers) else {
            return nil
        }
        let key = accountPeerId.toInt64()
        self.lock.lock()
        let result = self.personalChannelByAccount[key]
        self.lock.unlock()
        return result
    }

    public func personalChannelSignal(for accountPeerId: PeerId) -> Signal<GhostPersonalChannelOverride?, NoError> {
        let key = accountPeerId.toInt64()
        return combineLatest(self.personalChannelPromise.get(), GhostLicenseManager.shared.stateSignal)
        |> map { map, licenseState in
            if case let .unlocked(_, _, _, _, mask) = licenseState,
               (mask & GhostLicenseManager.FeatureBits.channelSubscribers) != 0 {
                return map[key]
            }
            return nil
        }
        |> distinctUntilChanged
    }

    public func setPersonalChannel(_ value: GhostPersonalChannelOverride?, for accountPeerId: PeerId) {
        let key = accountPeerId.toInt64()
        self.lock.lock()
        var updated = self.personalChannelByAccount
        if let value {
            updated[key] = value
        } else {
            updated.removeValue(forKey: key)
        }
        let changed = updated != self.personalChannelByAccount
        if changed {
            self.personalChannelByAccount = updated
            Self.save(updated, forKey: Keys.personalChannelByAccount)
        }
        self.lock.unlock()
        if changed {
            self.personalChannelPromise.set(updated)
        }
    }

    // MARK: - Stars Balance & Transactions

    public func starsBalance(for accountPeerId: PeerId) -> Int64 {
        guard self.hasFeature(GhostLicenseManager.FeatureBits.customStars) else {
            return 0
        }
        let key = accountPeerId.toInt64()
        self.lock.lock()
        let existing = self.starsBalanceByAccount[key]
        self.lock.unlock()
        if let existing {
            return max(0, existing)
        }
        let fallback = max(0, CustomLauncherSettings.shared.current.customStarsBalance)
        self.setStarsBalance(fallback, for: accountPeerId, syncLegacy: false)
        return fallback
    }

    public func starsBalanceSignal(for accountPeerId: PeerId) -> Signal<Int64, NoError> {
        let key = accountPeerId.toInt64()
        return combineLatest(
            self.starsBalancePromise.get(),
            CustomLauncherSettings.shared.signal,
            GhostLicenseManager.shared.stateSignal
        )
        |> map { map, settings, licenseState in
            if case let .unlocked(_, _, _, _, mask) = licenseState,
               (mask & GhostLicenseManager.FeatureBits.customStars) != 0,
               settings.customStarsBalanceEnabled {
                return max(0, map[key] ?? settings.customStarsBalance)
            }
            return 0
        }
        |> distinctUntilChanged
    }

    public func setStarsBalance(_ amount: Int64, for accountPeerId: PeerId, syncLegacy: Bool = true) {
        let clamped = max(0, amount)
        let key = accountPeerId.toInt64()
        self.lock.lock()
        var updated = self.starsBalanceByAccount
        updated[key] = clamped
        let changed = updated != self.starsBalanceByAccount
        if changed {
            self.starsBalanceByAccount = updated
            Self.save(updated, forKey: Keys.starsBalanceByAccount)
        }
        self.lock.unlock()
        if changed {
            self.starsBalancePromise.set(updated)
        }
        if syncLegacy && CustomLauncherSettings.shared.current.customStarsBalance != clamped {
            CustomLauncherSettings.shared.update { settings in
                settings.customStarsBalance = clamped
            }
        }
    }

    @discardableResult
    public func deductStars(_ amount: Int64, for accountPeerId: PeerId) -> Bool {
        guard amount > 0 else {
            return true
        }
        let current = self.starsBalance(for: accountPeerId)
        guard current >= amount else {
            return false
        }
        self.setStarsBalance(current - amount, for: accountPeerId)
        return true
    }

    public func addStars(_ amount: Int64, for accountPeerId: PeerId) {
        guard amount > 0 else {
            return
        }
        let current = self.starsBalance(for: accountPeerId)
        self.setStarsBalance(current + amount, for: accountPeerId)
    }

    public func starsTransactions(for accountPeerId: PeerId) -> [GhostLocalStarTransaction] {
        guard self.hasFeature(GhostLicenseManager.FeatureBits.customStars) else {
            return []
        }
        let key = accountPeerId.toInt64()
        self.lock.lock()
        let result = self.starsTransactionsByAccount[key] ?? []
        self.lock.unlock()
        return result
    }

    public func starsTransactionsSignal(for accountPeerId: PeerId) -> Signal<[GhostLocalStarTransaction], NoError> {
        let key = accountPeerId.toInt64()
        return combineLatest(self.starsTransactionsPromise.get(), GhostLicenseManager.shared.stateSignal)
        |> map { map, licenseState in
            if case let .unlocked(_, _, _, _, mask) = licenseState,
               (mask & GhostLicenseManager.FeatureBits.customStars) != 0 {
                return map[key] ?? []
            }
            return []
        }
        |> distinctUntilChanged
    }

    public func addStarTransaction(_ transaction: GhostLocalStarTransaction, for accountPeerId: PeerId) {
        let key = accountPeerId.toInt64()
        self.lock.lock()
        var updated = self.starsTransactionsByAccount
        var list = updated[key] ?? []
        list.insert(transaction, at: 0)
        if list.count > 200 {
            list.removeLast(list.count - 200)
        }
        updated[key] = list
        self.starsTransactionsByAccount = updated
        Self.save(updated, forKey: Keys.starsTransactionsByAccount)
        self.lock.unlock()
        self.starsTransactionsPromise.set(updated)
    }

    // MARK: - Dynamic Star Rating

    public func starRatingSpent(for accountPeerId: PeerId) -> Int64 {
        guard self.hasFeature(GhostLicenseManager.FeatureBits.customStars) else {
            return 0
        }
        let key = accountPeerId.toInt64()
        self.lock.lock()
        let value = self.starRatingSpentByAccount[key] ?? 0
        self.lock.unlock()
        return max(0, value)
    }

    public func starRatingSpentSignal(for accountPeerId: PeerId) -> Signal<Int64, NoError> {
        let key = accountPeerId.toInt64()
        return combineLatest(self.starRatingSpentPromise.get(), GhostLicenseManager.shared.stateSignal)
        |> map { map, licenseState in
            if case let .unlocked(_, _, _, _, mask) = licenseState,
               (mask & GhostLicenseManager.FeatureBits.customStars) != 0 {
                return max(0, map[key] ?? 0)
            }
            return 0
        }
        |> distinctUntilChanged
    }

    public func addStarRatingSpent(_ amount: Int64, for accountPeerId: PeerId) {
        guard amount > 0 else {
            return
        }
        let key = accountPeerId.toInt64()
        self.lock.lock()
        var updated = self.starRatingSpentByAccount
        updated[key] = max(0, (updated[key] ?? 0) + amount)
        self.starRatingSpentByAccount = updated
        Self.save(updated, forKey: Keys.starRatingSpentByAccount)
        self.lock.unlock()
        self.starRatingSpentPromise.set(updated)
    }

    public func resetStarRatingSpent(for accountPeerId: PeerId) {
        let key = accountPeerId.toInt64()
        self.lock.lock()
        var updated = self.starRatingSpentByAccount
        updated.removeValue(forKey: key)
        self.starRatingSpentByAccount = updated
        Self.save(updated, forKey: Keys.starRatingSpentByAccount)
        self.lock.unlock()
        self.starRatingSpentPromise.set(updated)
    }

    // MARK: - Star Reactions & Custom Emoji Reactions

    public func starReaction(accountPeerId: PeerId, messageId: MessageId) -> GhostLocalStarReaction? {
        guard self.hasFeature(GhostLicenseManager.FeatureBits.customStars),
              CustomLauncherSettings.shared.current.customStarsBalanceEnabled else {
            return nil
        }
        let accountKey = accountPeerId.toInt64()
        let msgKey = Self.messageKey(messageId)
        self.lock.lock()
        let value = self.starReactionsByAccount[accountKey]?[msgKey]
        self.lock.unlock()
        return value
    }

    public func addStarReaction(accountPeerId: PeerId, messageId: MessageId, count: Int32, isAnonymous: Bool, senderPeerId: PeerId?) {
        guard count > 0 else {
            return
        }
        let accountKey = accountPeerId.toInt64()
        let msgKey = Self.messageKey(messageId)
        self.lock.lock()
        var updated = self.starReactionsByAccount
        var msgMap = updated[accountKey] ?? [:]
        let previous = msgMap[msgKey]
        let newCount = (previous?.count ?? 0) + count
        msgMap[msgKey] = GhostLocalStarReaction(
            count: newCount,
            isAnonymous: isAnonymous,
            senderPeerId: senderPeerId?.toInt64() ?? previous?.senderPeerId
        )
        updated[accountKey] = msgMap
        self.starReactionsByAccount = updated
        Self.save(updated, forKey: Keys.starReactionsByAccount)
        self.lock.unlock()
    }

    public func customEmojiReactions(accountPeerId: PeerId, messageId: MessageId) -> [Int64] {
        guard self.hasFeature(GhostLicenseManager.FeatureBits.customStatus),
              CustomLauncherSettings.shared.current.customPremiumEnabled else {
            return []
        }
        let accountKey = accountPeerId.toInt64()
        let msgKey = Self.messageKey(messageId)
        self.lock.lock()
        let value = self.customEmojiReactionsByAccount[accountKey]?[msgKey] ?? []
        self.lock.unlock()
        return value
    }

    public func setCustomEmojiReactions(_ fileIds: [Int64], accountPeerId: PeerId, messageId: MessageId) {
        let accountKey = accountPeerId.toInt64()
        let msgKey = Self.messageKey(messageId)
        self.lock.lock()
        var updated = self.customEmojiReactionsByAccount
        var msgMap = updated[accountKey] ?? [:]
        if fileIds.isEmpty {
            msgMap.removeValue(forKey: msgKey)
        } else {
            msgMap[msgKey] = fileIds
        }
        if msgMap.isEmpty {
            updated.removeValue(forKey: accountKey)
        } else {
            updated[accountKey] = msgMap
        }
        self.customEmojiReactionsByAccount = updated
        Self.save(updated, forKey: Keys.customEmojiReactionsByAccount)
        self.lock.unlock()
    }

    // MARK: - Custom Emoji Entities Overlay

    public func customEmojiEntities(accountPeerId: PeerId, messageId: MessageId) -> [GhostSavedCustomEmojiEntity] {
        guard self.hasFeature(GhostLicenseManager.FeatureBits.customStatus),
              CustomLauncherSettings.shared.current.customPremiumEnabled else {
            return []
        }
        let accountKey = accountPeerId.toInt64()
        let msgKey = Self.messageKey(messageId)
        self.lock.lock()
        let value = self.customEmojiEntitiesByAccount[accountKey]?[msgKey] ?? []
        self.lock.unlock()
        return value
    }

    public func saveCustomEmojiEntities(_ entities: [GhostSavedCustomEmojiEntity], accountPeerId: PeerId, messageId: MessageId) {
        guard !entities.isEmpty else {
            return
        }
        let accountKey = accountPeerId.toInt64()
        let msgKey = Self.messageKey(messageId)
        self.lock.lock()
        var updated = self.customEmojiEntitiesByAccount
        var msgMap = updated[accountKey] ?? [:]
        msgMap[msgKey] = entities
        updated[accountKey] = msgMap
        self.customEmojiEntitiesByAccount = updated
        Self.save(updated, forKey: Keys.customEmojiEntitiesByAccount)
        self.lock.unlock()
    }

    // MARK: - Visual Telegram Premium Overlay

    public func premiumOverlay(for accountPeerId: PeerId) -> GhostPremiumAccountOverlay {
        guard self.hasFeature(GhostLicenseManager.FeatureBits.customStatus) else {
            return GhostPremiumAccountOverlay()
        }
        let key = accountPeerId.toInt64()
        self.lock.lock()
        let result = self.premiumOverlayByAccount[key] ?? GhostPremiumAccountOverlay()
        self.lock.unlock()
        return result
    }

    public func premiumOverlaySignal(for accountPeerId: PeerId) -> Signal<GhostPremiumAccountOverlay, NoError> {
        let key = accountPeerId.toInt64()
        return combineLatest(self.premiumOverlayPromise.get(), GhostLicenseManager.shared.stateSignal)
        |> map { map, licenseState in
            if case let .unlocked(_, _, _, _, mask) = licenseState,
               (mask & GhostLicenseManager.FeatureBits.customStatus) != 0 {
                return map[key] ?? GhostPremiumAccountOverlay()
            }
            return GhostPremiumAccountOverlay()
        }
        |> distinctUntilChanged
    }

    public func updatePremiumOverlay(for accountPeerId: PeerId, _ transform: (inout GhostPremiumAccountOverlay) -> Void) {
        let key = accountPeerId.toInt64()
        self.lock.lock()
        var updated = self.premiumOverlayByAccount
        var item = updated[key] ?? GhostPremiumAccountOverlay()
        transform(&item)
        updated[key] = item
        self.premiumOverlayByAccount = updated
        Self.save(updated, forKey: Keys.premiumOverlayByAccount)
        self.lock.unlock()
        self.premiumOverlayPromise.set(updated)
    }

    public func clearPremiumOverlay(for accountPeerId: PeerId) {
        let key = accountPeerId.toInt64()
        self.lock.lock()
        var updated = self.premiumOverlayByAccount
        updated.removeValue(forKey: key)
        self.premiumOverlayByAccount = updated
        Self.save(updated, forKey: Keys.premiumOverlayByAccount)
        self.lock.unlock()
        self.premiumOverlayPromise.set(updated)
    }

    public func recordRealUserSnapshot(_ user: TelegramUser, for accountPeerId: PeerId) {
        guard user.id == accountPeerId else {
            return
        }
        let key = accountPeerId.toInt64()
        let snapshot = GhostRealUserSnapshot(user: user)
        self.lock.lock()
        var updated = self.realUserSnapshotByAccount
        if updated[key] != snapshot {
            updated[key] = snapshot
            self.realUserSnapshotByAccount = updated
            Self.save(updated, forKey: Keys.realUserSnapshotByAccount)
        }
        self.lock.unlock()
    }

    public func realUserSnapshot(for accountPeerId: PeerId) -> GhostRealUserSnapshot? {
        let key = accountPeerId.toInt64()
        self.lock.lock()
        let result = self.realUserSnapshotByAccount[key]
        self.lock.unlock()
        return result
    }

    public func applyUserOverlay(to user: TelegramUser, accountPeerId: PeerId, captureSnapshot: Bool) -> TelegramUser {
        guard user.id == accountPeerId else {
            return user
        }
        if captureSnapshot {
            self.recordRealUserSnapshot(user, for: accountPeerId)
        }
        let settings = CustomLauncherSettings.shared.current
        if settings.customPremiumEnabled {
            let overlay = self.premiumOverlay(for: accountPeerId)
            var flags = user.flags
            flags.insert(.isPremium)
            let emojiStatus = overlay.hasEmojiStatusOverride ? overlay.emojiStatus : user.emojiStatus
            let nameColor = overlay.hasNameColorOverride ? overlay.nameColor?.peerColor : user.nameColor
            let backgroundEmojiId = overlay.hasBackgroundEmojiOverride ? overlay.backgroundEmojiId : user.backgroundEmojiId
            let profileColor = overlay.hasProfileColorOverride ? overlay.profileColorRaw.map(PeerNameColor.init(rawValue:)) : user.profileColor
            let profileBackgroundEmojiId = overlay.hasProfileBackgroundEmojiOverride ? overlay.profileBackgroundEmojiId : user.profileBackgroundEmojiId

            return TelegramUser(
                id: user.id,
                accessHash: user.accessHash,
                firstName: user.firstName,
                lastName: user.lastName,
                username: user.username,
                phone: user.phone,
                photo: user.photo,
                botInfo: user.botInfo,
                restrictionInfo: user.restrictionInfo,
                flags: flags,
                emojiStatus: emojiStatus,
                usernames: user.usernames,
                storiesHidden: user.storiesHidden,
                nameColor: nameColor,
                backgroundEmojiId: backgroundEmojiId,
                profileColor: profileColor,
                profileBackgroundEmojiId: profileBackgroundEmojiId,
                subscriberCount: user.subscriberCount,
                verificationIconFileId: user.verificationIconFileId,
                linkedCommunityId: user.linkedCommunityId
            )
        } else if let snapshot = self.realUserSnapshot(for: accountPeerId) {
            var flags = user.flags
            if snapshot.isPremium {
                flags.insert(.isPremium)
            } else {
                flags.remove(.isPremium)
            }
            return TelegramUser(
                id: user.id,
                accessHash: user.accessHash,
                firstName: user.firstName,
                lastName: user.lastName,
                username: user.username,
                phone: user.phone,
                photo: user.photo,
                botInfo: user.botInfo,
                restrictionInfo: user.restrictionInfo,
                flags: flags,
                emojiStatus: snapshot.emojiStatus,
                usernames: user.usernames,
                storiesHidden: user.storiesHidden,
                nameColor: snapshot.nameColor?.peerColor,
                backgroundEmojiId: snapshot.backgroundEmojiId,
                profileColor: snapshot.profileColorRaw.map(PeerNameColor.init(rawValue:)),
                profileBackgroundEmojiId: snapshot.profileBackgroundEmojiId,
                subscriberCount: user.subscriberCount,
                verificationIconFileId: user.verificationIconFileId,
                linkedCommunityId: user.linkedCommunityId
            )
        }
        return user
    }
}
