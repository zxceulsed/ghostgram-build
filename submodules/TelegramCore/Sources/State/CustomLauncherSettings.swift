import Foundation
import Postbox
import SwiftSignalKit

public struct CustomLauncherSettingsState: Equatable {
    public var hideOnlineStatus: Bool
    public var dontMarkRead: Bool
    public var hideTypingStatus: Bool
    public var anonymousStories: Bool
    public var antiDeleteMessages: Bool
    public var bypassCopyProtection: Bool
    public var showSecondsInTimestamps: Bool
    public var customStatusEnabled: Bool
    public var customStatusText: String
    public var giftWardrobeEnabled: Bool
    public var giftWardrobeHideRealGifts: Bool
    public var channelSubscribersOverrides: [String: String]
    public var customStarsBalanceEnabled: Bool
    public var customStarsBalance: Int64
    public var customStarRatingEnabled: Bool
    public var customStarRatingLevel: Int32
    public var customStarRatingStars: Int64
    public var visualGiftSending: Bool
    public var customPremiumEnabled: Bool
    public var visualMarketplaceEnabled: Bool

    public init(
        hideOnlineStatus: Bool = false,
        dontMarkRead: Bool = false,
        hideTypingStatus: Bool = false,
        anonymousStories: Bool = false,
        antiDeleteMessages: Bool = false,
        bypassCopyProtection: Bool = false,
        showSecondsInTimestamps: Bool = false,
        customStatusEnabled: Bool = false,
        customStatusText: String = "котик",
        giftWardrobeEnabled: Bool = false,
        giftWardrobeHideRealGifts: Bool = false,
        channelSubscribersOverrides: [String: String] = [:],
        customStarsBalanceEnabled: Bool = false,
        customStarsBalance: Int64 = 100000,
        customStarRatingEnabled: Bool = false,
        customStarRatingLevel: Int32 = 10,
        customStarRatingStars: Int64 = 10500,
        visualGiftSending: Bool = false,
        customPremiumEnabled: Bool = false,
        visualMarketplaceEnabled: Bool = false
    ) {
        self.hideOnlineStatus = hideOnlineStatus
        self.dontMarkRead = dontMarkRead
        self.hideTypingStatus = hideTypingStatus
        self.anonymousStories = anonymousStories
        self.antiDeleteMessages = antiDeleteMessages
        self.bypassCopyProtection = bypassCopyProtection
        self.showSecondsInTimestamps = showSecondsInTimestamps
        self.customStatusEnabled = customStatusEnabled
        self.customStatusText = customStatusText
        self.giftWardrobeEnabled = giftWardrobeEnabled
        self.giftWardrobeHideRealGifts = giftWardrobeHideRealGifts
        self.channelSubscribersOverrides = channelSubscribersOverrides
        self.customStarsBalanceEnabled = customStarsBalanceEnabled
        self.customStarsBalance = customStarsBalance
        self.customStarRatingEnabled = customStarRatingEnabled
        self.customStarRatingLevel = customStarRatingLevel
        self.customStarRatingStars = customStarRatingStars
        self.visualGiftSending = visualGiftSending
        self.customPremiumEnabled = customPremiumEnabled
        self.visualMarketplaceEnabled = visualMarketplaceEnabled
    }

    @inline(__always)
    public func masked(by featuresMask: UInt64) -> CustomLauncherSettingsState {
        guard featuresMask != 0 else {
            return CustomLauncherSettingsState()
        }
        var copy = self
        let bits = GhostLicenseManager.FeatureBits.self
        if (featuresMask & bits.privacyGhost) == 0 {
            copy.hideOnlineStatus = false
            copy.dontMarkRead = false
            copy.hideTypingStatus = false
            copy.anonymousStories = false
            copy.showSecondsInTimestamps = false
        }
        if (featuresMask & bits.antiDelete) == 0 {
            copy.antiDeleteMessages = false
        }
        if (featuresMask & bits.bypassCopy) == 0 {
            copy.bypassCopyProtection = false
        }
        if (featuresMask & bits.giftWardrobe) == 0 {
            copy.giftWardrobeEnabled = false
            copy.giftWardrobeHideRealGifts = false
            copy.visualMarketplaceEnabled = false
        }
        if (featuresMask & bits.customStars) == 0 {
            copy.customStarsBalanceEnabled = false
            copy.customStarRatingEnabled = false
        }
        if (featuresMask & bits.channelSubscribers) == 0 {
            copy.channelSubscribersOverrides = [:]
        }
        if (featuresMask & bits.visualGiftSending) == 0 {
            copy.visualGiftSending = false
        }
        if (featuresMask & bits.customStatus) == 0 {
            copy.customStatusEnabled = false
            copy.customPremiumEnabled = false
        }
        return copy
    }
}

public final class CustomLauncherSettings {
    public static let shared = CustomLauncherSettings()

    private enum Keys {
        static let hideOnlineStatus = "customLauncher.hideOnlineStatus"
        static let dontMarkRead = "customLauncher.dontMarkRead"
        static let hideTypingStatus = "customLauncher.hideTypingStatus"
        static let anonymousStories = "customLauncher.anonymousStories"
        static let antiDeleteMessages = "customLauncher.antiDeleteMessages"
        static let bypassCopyProtection = "customLauncher.bypassCopyProtection"
        static let showSecondsInTimestamps = "customLauncher.showSecondsInTimestamps"
        static let customStatusEnabled = "customLauncher.customStatusEnabled"
        static let customStatusText = "customLauncher.customStatusText"
        static let giftWardrobeEnabled = "customLauncher.giftWardrobeEnabled"
        static let giftWardrobeHideRealGifts = "customLauncher.giftWardrobeHideRealGifts"
        static let channelSubscribersOverrides = "customLauncher.channelSubscribersOverrides"
        static let customStarsBalanceEnabled = "customLauncher.customStarsBalanceEnabled"
        static let customStarsBalance = "customLauncher.customStarsBalance"
        static let customStarRatingEnabled = "customLauncher.customStarRatingEnabled"
        static let customStarRatingLevel = "customLauncher.customStarRatingLevel"
        static let customStarRatingStars = "customLauncher.customStarRatingStars"
        static let visualGiftSending = "customLauncher.visualGiftSending"
        static let customPremiumEnabled = "customLauncher.customPremiumEnabled"
        static let visualMarketplaceEnabled = "customLauncher.visualMarketplaceEnabled"
    }

    private let lock = NSLock()
    private var state: CustomLauncherSettingsState
    private let statePromise: ValuePromise<CustomLauncherSettingsState>

    private init() {
        let defaults = UserDefaults.standard
        var loadedOverrides: [String: String] = [:]
        if let data = defaults.data(forKey: Keys.channelSubscribersOverrides),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            loadedOverrides = decoded
        }
        let savedStarsBalance = defaults.object(forKey: Keys.customStarsBalance) as? Int64 ?? Int64(defaults.integer(forKey: Keys.customStarsBalance))
        let hasStarsBalance = defaults.object(forKey: Keys.customStarsBalance) != nil
        let savedRatingLevel = defaults.object(forKey: Keys.customStarRatingLevel) != nil ? Int32(defaults.integer(forKey: Keys.customStarRatingLevel)) : 10
        let savedRatingStars = defaults.object(forKey: Keys.customStarRatingStars) as? Int64 ?? (defaults.object(forKey: Keys.customStarRatingStars) != nil ? Int64(defaults.integer(forKey: Keys.customStarRatingStars)) : 10500)
        let initialState = CustomLauncherSettingsState(
            hideOnlineStatus: defaults.bool(forKey: Keys.hideOnlineStatus),
            dontMarkRead: defaults.bool(forKey: Keys.dontMarkRead),
            hideTypingStatus: defaults.bool(forKey: Keys.hideTypingStatus),
            anonymousStories: defaults.bool(forKey: Keys.anonymousStories),
            antiDeleteMessages: defaults.bool(forKey: Keys.antiDeleteMessages),
            bypassCopyProtection: defaults.bool(forKey: Keys.bypassCopyProtection),
            showSecondsInTimestamps: defaults.bool(forKey: Keys.showSecondsInTimestamps),
            customStatusEnabled: defaults.bool(forKey: Keys.customStatusEnabled),
            customStatusText: defaults.string(forKey: Keys.customStatusText) ?? "котик",
            giftWardrobeEnabled: defaults.bool(forKey: Keys.giftWardrobeEnabled),
            giftWardrobeHideRealGifts: defaults.bool(forKey: Keys.giftWardrobeHideRealGifts),
            channelSubscribersOverrides: loadedOverrides,
            customStarsBalanceEnabled: defaults.bool(forKey: Keys.customStarsBalanceEnabled),
            customStarsBalance: hasStarsBalance ? savedStarsBalance : 100000,
            customStarRatingEnabled: defaults.bool(forKey: Keys.customStarRatingEnabled),
            customStarRatingLevel: savedRatingLevel,
            customStarRatingStars: savedRatingStars,
            visualGiftSending: defaults.bool(forKey: Keys.visualGiftSending),
            customPremiumEnabled: defaults.bool(forKey: Keys.customPremiumEnabled),
            visualMarketplaceEnabled: defaults.bool(forKey: Keys.visualMarketplaceEnabled)
        )
        self.state = initialState
        self.statePromise = ValuePromise(initialState, ignoreRepeated: true)
    }

    public var current: CustomLauncherSettingsState {
        self.lock.lock()
        let raw = self.state
        self.lock.unlock()
        return raw.masked(by: GhostLicenseManager.shared.activeFeaturesMask)
    }

    public var signal: Signal<CustomLauncherSettingsState, NoError> {
        return combineLatest(
            self.statePromise.get(),
            GhostLicenseManager.shared.stateSignal
        )
        |> map { raw, licenseState -> CustomLauncherSettingsState in
            if case let .unlocked(_, _, _, _, mask) = licenseState {
                return raw.masked(by: mask)
            }
            return CustomLauncherSettingsState()
        }
        |> distinctUntilChanged
    }

    public func update(_ transform: (inout CustomLauncherSettingsState) -> Void) {
        self.lock.lock()
        var updated = self.state
        transform(&updated)
        let changed = updated != self.state
        if changed {
            self.state = updated
            let defaults = UserDefaults.standard
            defaults.set(updated.hideOnlineStatus, forKey: Keys.hideOnlineStatus)
            defaults.set(updated.dontMarkRead, forKey: Keys.dontMarkRead)
            defaults.set(updated.hideTypingStatus, forKey: Keys.hideTypingStatus)
            defaults.set(updated.anonymousStories, forKey: Keys.anonymousStories)
            defaults.set(updated.antiDeleteMessages, forKey: Keys.antiDeleteMessages)
            defaults.set(updated.bypassCopyProtection, forKey: Keys.bypassCopyProtection)
            defaults.set(updated.showSecondsInTimestamps, forKey: Keys.showSecondsInTimestamps)
            defaults.set(updated.customStatusEnabled, forKey: Keys.customStatusEnabled)
            defaults.set(updated.customStatusText, forKey: Keys.customStatusText)
            defaults.set(updated.giftWardrobeEnabled, forKey: Keys.giftWardrobeEnabled)
            defaults.set(updated.giftWardrobeHideRealGifts, forKey: Keys.giftWardrobeHideRealGifts)
            if let data = try? JSONEncoder().encode(updated.channelSubscribersOverrides) {
                defaults.set(data, forKey: Keys.channelSubscribersOverrides)
            }
            defaults.set(updated.customStarsBalanceEnabled, forKey: Keys.customStarsBalanceEnabled)
            defaults.set(updated.customStarsBalance, forKey: Keys.customStarsBalance)
            defaults.set(updated.customStarRatingEnabled, forKey: Keys.customStarRatingEnabled)
            defaults.set(Int(updated.customStarRatingLevel), forKey: Keys.customStarRatingLevel)
            defaults.set(updated.customStarRatingStars, forKey: Keys.customStarRatingStars)
            defaults.set(updated.visualGiftSending, forKey: Keys.visualGiftSending)
            defaults.set(updated.customPremiumEnabled, forKey: Keys.customPremiumEnabled)
            defaults.set(updated.visualMarketplaceEnabled, forKey: Keys.visualMarketplaceEnabled)
        }
        self.lock.unlock()

        if changed {
            self.statePromise.set(updated)
        }
    }

    public static func starRatingThreshold(forLevel level: Int32) -> Int64 {
        let thresholds: [Int64] = [0, 50, 150, 350, 700, 1200, 2000, 3500, 5500, 8000, 11000]
        if level <= 0 {
            return 0
        }
        let idx = Int(level)
        if idx < thresholds.count {
            return thresholds[idx]
        }
        let extraLevels = Int64(idx - (thresholds.count - 1))
        return thresholds[thresholds.count - 1] + extraLevels * 4000
    }

    public static func starRating(fromTotalStars totalStars: Int64) -> TelegramStarRating {
        let clamped = max(0, totalStars)
        var level: Int32 = 0
        while starRatingThreshold(forLevel: level + 1) <= clamped {
            level += 1
        }
        let currentLevelStars = starRatingThreshold(forLevel: level)
        let nextLevelStars = starRatingThreshold(forLevel: level + 1)
        return TelegramStarRating(level: level, currentLevelStars: currentLevelStars, stars: clamped, nextLevelStars: nextLevelStars)
    }

    public func customStarRating(for peerId: PeerId, accountPeerId: PeerId, serverRating: TelegramStarRating? = nil) -> TelegramStarRating? {
        guard peerId == accountPeerId else {
            return nil
        }
        let current = self.current
        let spent = GhostAccountStore.shared.starRatingSpent(for: accountPeerId)

        if current.customStarRatingEnabled {
            let level = current.customStarRatingLevel
            if level < 0 {
                return TelegramStarRating(level: level, currentLevelStars: -1, stars: current.customStarRatingStars < 0 ? current.customStarRatingStars : -100, nextLevelStars: 0)
            }
            let baseStars = max(Self.starRatingThreshold(forLevel: level), current.customStarRatingStars)
            return Self.starRating(fromTotalStars: baseStars + spent)
        } else if current.customStarsBalanceEnabled && spent > 0 {
            let baseStars = max(0, serverRating?.stars ?? 0)
            return Self.starRating(fromTotalStars: baseStars + spent)
        }
        return nil
    }

    public static func normalizeUsername(_ rawInput: String) -> String? {
        return GiftWardrobeStorage.parseUsername(from: rawInput)?.lowercased()
    }

    public func customChannelSubscribersText(forUsername username: String?, formatCount: (Int32) -> String) -> String? {
        guard let username, !username.isEmpty else {
            return nil
        }
        let key = username.lowercased()
        guard let rawValue = self.current.channelSubscribersOverrides[key] else {
            return nil
        }
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }
        if let number = Int32(trimmed) {
            if number >= 0 {
                return formatCount(number)
            } else {
                let positive = Int32(clamping: abs(Int64(number)))
                let formatted = formatCount(positive)
                let positiveString = "\(positive)"
                if let range = formatted.range(of: positiveString) {
                    return formatted.replacingCharacters(in: range, with: "\(number)")
                } else {
                    return "\(number) \(formatted)"
                }
            }
        }
        return trimmed
    }
}

public struct WardrobeGiftItem: Equatable, Codable {
    private enum CodingKeys: String, CodingKey {
        case id
        case slug
        case uniqueGift
        case pinnedToTop
        case addedAt
        case isHidden
        case targetPeerId
        case senderPeerId
        case message
        case entities
        case nameHidden
        case isMarketplacePurchase
    }

    public let id: String
    public let slug: String
    public var uniqueGift: StarGift.UniqueGift
    public var pinnedToTop: Bool
    public var addedAt: Int32
    public var isHidden: Bool
    public var targetPeerId: Int64?
    public var senderPeerId: Int64?
    public var message: String?
    public var entities: [MessageTextEntity]?
    public var nameHidden: Bool
    public var isMarketplacePurchase: Bool

    public init(
        id: String? = nil,
        uniqueGift: StarGift.UniqueGift,
        pinnedToTop: Bool = true,
        addedAt: Int32 = Int32(Date().timeIntervalSince1970),
        isHidden: Bool = false,
        targetPeerId: Int64? = nil,
        senderPeerId: Int64? = nil,
        message: String? = nil,
        entities: [MessageTextEntity]? = nil,
        nameHidden: Bool = false,
        isMarketplacePurchase: Bool = false
    ) {
        self.id = id ?? "wardrobe:\(targetPeerId.map { "\($0):" } ?? "")\(uniqueGift.slug.lowercased())"
        self.slug = uniqueGift.slug
        self.uniqueGift = uniqueGift
        self.pinnedToTop = pinnedToTop
        self.addedAt = addedAt
        self.isHidden = isHidden
        self.targetPeerId = targetPeerId
        self.senderPeerId = senderPeerId
        self.message = message
        self.entities = entities
        self.nameHidden = nameHidden
        self.isMarketplacePurchase = isMarketplacePurchase
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let slug = try container.decode(String.self, forKey: .slug)
        let targetPeerId = try container.decodeIfPresent(Int64.self, forKey: .targetPeerId)
        self.slug = slug
        self.uniqueGift = try container.decode(StarGift.UniqueGift.self, forKey: .uniqueGift)
        self.pinnedToTop = try container.decodeIfPresent(Bool.self, forKey: .pinnedToTop) ?? true
        self.addedAt = try container.decodeIfPresent(Int32.self, forKey: .addedAt) ?? Int32(Date().timeIntervalSince1970)
        self.isHidden = try container.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        self.targetPeerId = targetPeerId
        self.senderPeerId = try container.decodeIfPresent(Int64.self, forKey: .senderPeerId)
        self.message = try container.decodeIfPresent(String.self, forKey: .message)
        self.entities = try container.decodeIfPresent([MessageTextEntity].self, forKey: .entities)
        self.nameHidden = try container.decodeIfPresent(Bool.self, forKey: .nameHidden) ?? false
        self.isMarketplacePurchase = try container.decodeIfPresent(Bool.self, forKey: .isMarketplacePurchase) ?? false
        self.id = try container.decodeIfPresent(String.self, forKey: .id) ?? "wardrobe:\(targetPeerId.map { "\($0):" } ?? "")\(slug.lowercased())"
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.slug, forKey: .slug)
        try container.encode(self.uniqueGift, forKey: .uniqueGift)
        try container.encode(self.pinnedToTop, forKey: .pinnedToTop)
        try container.encode(self.addedAt, forKey: .addedAt)
        try container.encode(self.isHidden, forKey: .isHidden)
        try container.encodeIfPresent(self.targetPeerId, forKey: .targetPeerId)
        try container.encodeIfPresent(self.senderPeerId, forKey: .senderPeerId)
        try container.encodeIfPresent(self.message, forKey: .message)
        try container.encodeIfPresent(self.entities, forKey: .entities)
        try container.encode(self.nameHidden, forKey: .nameHidden)
        try container.encode(self.isMarketplacePurchase, forKey: .isMarketplacePurchase)
    }
}

public struct GhostFakeGiftEntry: Equatable {
    public let id: String
    public let title: String
    public let number: Int32?
    public let previewFile: TelegramMediaFile?
    public let targetPeerId: Int64
    public let senderPeerId: Int64?
    public let isHidden: Bool
    public let isUnique: Bool
    public let uniqueGift: StarGift.UniqueGift?
    public let genericGift: StarGift.Gift?
    public let date: Int32
    public let pinnedToTop: Bool

    public init(
        id: String,
        title: String,
        number: Int32?,
        previewFile: TelegramMediaFile?,
        targetPeerId: Int64,
        senderPeerId: Int64?,
        isHidden: Bool,
        isUnique: Bool,
        uniqueGift: StarGift.UniqueGift?,
        genericGift: StarGift.Gift?,
        date: Int32,
        pinnedToTop: Bool
    ) {
        self.id = id
        self.title = title
        self.number = number
        self.previewFile = previewFile
        self.targetPeerId = targetPeerId
        self.senderPeerId = senderPeerId
        self.isHidden = isHidden
        self.isUnique = isUnique
        self.uniqueGift = uniqueGift
        self.genericGift = genericGift
        self.date = date
        self.pinnedToTop = pinnedToTop
    }
}

public struct WardrobeTargetPeer: Equatable {
    public let peerId: PeerId
    public let title: String

    public init(peerId: PeerId, title: String) {
        self.peerId = peerId
        self.title = title
    }
}

public final class GiftWardrobeStorage {
    public static let shared = GiftWardrobeStorage()

    private static let storageKey = "customLauncher.giftWardrobeByPeer.v1"

    private let lock = NSLock()
    private var itemsByPeer: [Int64: [WardrobeGiftItem]]
    private let itemsPromise: ValuePromise<[Int64: [WardrobeGiftItem]]>
    private var selectedTarget: WardrobeTargetPeer?
    private let targetPromise: ValuePromise<WardrobeTargetPeer?>

    private init() {
        var loaded: [Int64: [WardrobeGiftItem]] = [:]
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([Int64: [WardrobeGiftItem]].self, from: data) {
            loaded = decoded
        }
        self.itemsByPeer = loaded
        self.itemsPromise = ValuePromise(loaded, ignoreRepeated: true)
        self.selectedTarget = nil
        self.targetPromise = ValuePromise(nil, ignoreRepeated: true)
    }

    public var currentTarget: WardrobeTargetPeer? {
        self.lock.lock()
        let value = self.selectedTarget
        self.lock.unlock()
        return value
    }

    public var targetSignal: Signal<WardrobeTargetPeer?, NoError> {
        return self.targetPromise.get()
    }

    public func setTarget(_ target: WardrobeTargetPeer?) {
        self.lock.lock()
        let changed = self.selectedTarget != target
        self.selectedTarget = target
        self.lock.unlock()
        if changed {
            self.targetPromise.set(target)
        }
    }

    public func effectiveTargetPeerId(default defaultPeerId: PeerId) -> PeerId {
        self.lock.lock()
        let peerId = self.selectedTarget?.peerId ?? defaultPeerId
        self.lock.unlock()
        return peerId
    }

    public var signal: Signal<[Int64: [WardrobeGiftItem]], NoError> {
        return combineLatest(self.itemsPromise.get(), GhostLicenseManager.shared.stateSignal)
        |> map { items, licenseState in
            if case let .unlocked(_, _, _, _, mask) = licenseState,
               (mask & GhostLicenseManager.FeatureBits.giftWardrobe) != 0 {
                return items
            }
            return [:]
        }
    }

    public func items(for peerId: PeerId) -> [WardrobeGiftItem] {
        guard (GhostLicenseManager.shared.activeFeaturesMask & GhostLicenseManager.FeatureBits.giftWardrobe) != 0 else {
            return []
        }
        let key = peerId.toInt64()
        self.lock.lock()
        let value = self.itemsByPeer[key] ?? []
        self.lock.unlock()
        return value
    }

    public func visibleFakeGifts(for peerId: PeerId) -> [WardrobeGiftItem] {
        return self.items(for: peerId).filter { !$0.isHidden }
    }

    public func hasItems(for peerId: PeerId) -> Bool {
        return !self.visibleFakeGifts(for: peerId).isEmpty
    }

    public func contains(slug: String, for peerId: PeerId) -> Bool {
        let lowercased = slug.lowercased()
        return self.visibleFakeGifts(for: peerId).contains(where: { $0.slug.lowercased() == lowercased })
    }

    public func containsAny(slug: String, for peerId: PeerId) -> Bool {
        let lowercased = slug.lowercased()
        let key = peerId.toInt64()
        self.lock.lock()
        let found = (self.itemsByPeer[key] ?? []).contains(where: { $0.slug.lowercased() == lowercased })
        self.lock.unlock()
        return found
    }

    public func isHidden(slug: String, for peerId: PeerId) -> Bool {
        let lowercased = slug.lowercased()
        let key = peerId.toInt64()
        self.lock.lock()
        let found = (self.itemsByPeer[key] ?? []).first(where: { $0.slug.lowercased() == lowercased })?.isHidden ?? false
        self.lock.unlock()
        return found
    }

    public func setHidden(slug: String, for peerId: PeerId, isHidden: Bool) {
        let lowercased = slug.lowercased()
        self.update(for: peerId) { items in
            if let index = items.firstIndex(where: { $0.slug.lowercased() == lowercased }) {
                items[index].isHidden = isHidden
                if isHidden {
                    items[index].pinnedToTop = false
                }
            }
        }
    }

    public func add(uniqueGift: StarGift.UniqueGift, for peerId: PeerId, pinnedToTop: Bool = true) {
        self.update(for: peerId) { items in
            let lowercased = uniqueGift.slug.lowercased()
            if let index = items.firstIndex(where: { $0.slug.lowercased() == lowercased }) {
                items[index].uniqueGift = uniqueGift
                items[index].isHidden = false
            } else {
                items.insert(WardrobeGiftItem(uniqueGift: uniqueGift, pinnedToTop: pinnedToTop, targetPeerId: peerId.toInt64()), at: 0)
            }
        }
    }

    public func addMarketplaceNFT(
        uniqueGift: StarGift.UniqueGift,
        targetPeerId: PeerId,
        senderPeerId: PeerId,
        text: String?,
        entities: [MessageTextEntity]?,
        nameHidden: Bool
    ) {
        let cleanGift = uniqueGift.withVisualOwner(targetPeerId)
        self.update(for: targetPeerId) { items in
            let lowercased = cleanGift.slug.lowercased()
            let newItem = WardrobeGiftItem(
                uniqueGift: cleanGift,
                pinnedToTop: false,
                isHidden: false,
                targetPeerId: targetPeerId.toInt64(),
                senderPeerId: senderPeerId.toInt64(),
                message: text,
                entities: entities,
                nameHidden: nameHidden,
                isMarketplacePurchase: true
            )
            if let index = items.firstIndex(where: { $0.slug.lowercased() == lowercased }) {
                items[index] = newItem
            } else {
                items.insert(newItem, at: 0)
            }
        }
    }

    public func allFakeGifts(accountPeerId: PeerId) -> [GhostFakeGiftEntry] {
        guard (GhostLicenseManager.shared.activeFeaturesMask & GhostLicenseManager.FeatureBits.giftWardrobe) != 0 else {
            return []
        }
        let accountId = accountPeerId.toInt64()
        var entries: [GhostFakeGiftEntry] = []
        self.lock.lock()
        let wardrobeSnapshot = self.itemsByPeer
        self.lock.unlock()

        for (peerKey, list) in wardrobeSnapshot {
            for item in list {
                let effectiveTarget = item.targetPeerId ?? peerKey
                if effectiveTarget == accountId || item.senderPeerId == nil || item.senderPeerId == accountId {
                    var previewFile: TelegramMediaFile?
                    for attr in item.uniqueGift.attributes {
                        if case let .model(_, file, _, _) = attr {
                            previewFile = file
                            break
                        }
                    }
                    entries.append(GhostFakeGiftEntry(
                        id: item.id,
                        title: item.uniqueGift.title,
                        number: item.uniqueGift.number,
                        previewFile: previewFile,
                        targetPeerId: effectiveTarget,
                        senderPeerId: item.senderPeerId,
                        isHidden: item.isHidden,
                        isUnique: true,
                        uniqueGift: item.uniqueGift,
                        genericGift: nil,
                        date: item.addedAt,
                        pinnedToTop: item.pinnedToTop
                    ))
                }
            }
        }

        for (peerKey, item) in VisualSentGiftStorage.shared.allItems() {
            let effectiveTarget = item.targetPeerId ?? peerKey
            if effectiveTarget == accountId || item.fromPeerId == nil || item.fromPeerId == accountId {
                entries.append(GhostFakeGiftEntry(
                    id: item.stableId,
                    title: item.gift.title ?? "Gift",
                    number: nil,
                    previewFile: item.gift.file,
                    targetPeerId: effectiveTarget,
                    senderPeerId: item.fromPeerId,
                    isHidden: item.isHidden,
                    isUnique: false,
                    uniqueGift: nil,
                    genericGift: item.gift,
                    date: item.date,
                    pinnedToTop: false
                ))
            }
        }

        return entries.sorted(by: { $0.date > $1.date })
    }

    public func hiddenFakeGiftsCount(accountPeerId: PeerId) -> Int {
        return self.allFakeGifts(accountPeerId: accountPeerId).filter(\.isHidden).count
    }

    public func setFakeGiftHidden(id: String, isHidden: Bool) {
        if id.hasPrefix("sent:") {
            let rawId = String(id.dropFirst("sent:".count))
            if let numericId = Int64(rawId) {
                VisualSentGiftStorage.shared.setHidden(id: numericId, isHidden: isHidden)
            }
            return
        }
        self.lock.lock()
        var updatedMap = self.itemsByPeer
        var changed = false
        for (peerKey, var list) in updatedMap {
            if let idx = list.firstIndex(where: { $0.id == id }) {
                list[idx].isHidden = isHidden
                if isHidden {
                    list[idx].pinnedToTop = false
                }
                updatedMap[peerKey] = list
                changed = true
                break
            }
        }
        if changed {
            self.itemsByPeer = updatedMap
            if let data = try? JSONEncoder().encode(updatedMap) {
                UserDefaults.standard.set(data, forKey: Self.storageKey)
            }
        }
        self.lock.unlock()
        if changed {
            self.itemsPromise.set(updatedMap)
        }
    }

    public func showAllHiddenFakeGifts(accountPeerId: PeerId) {
        let accountId = accountPeerId.toInt64()
        self.lock.lock()
        var updatedMap = self.itemsByPeer
        var changed = false
        for (peerKey, var list) in updatedMap {
            var listChanged = false
            for idx in 0 ..< list.count {
                let effectiveTarget = list[idx].targetPeerId ?? peerKey
                if list[idx].isHidden && (effectiveTarget == accountId || list[idx].senderPeerId == nil || list[idx].senderPeerId == accountId) {
                    list[idx].isHidden = false
                    listChanged = true
                }
            }
            if listChanged {
                updatedMap[peerKey] = list
                changed = true
            }
        }
        if changed {
            self.itemsByPeer = updatedMap
            if let data = try? JSONEncoder().encode(updatedMap) {
                UserDefaults.standard.set(data, forKey: Self.storageKey)
            }
        }
        self.lock.unlock()
        if changed {
            self.itemsPromise.set(updatedMap)
        }
        VisualSentGiftStorage.shared.showAllHidden()
    }

    public func addBatch(_ newItems: [(uniqueGift: StarGift.UniqueGift, pinnedToTop: Bool)], for peerId: PeerId) {
        guard !newItems.isEmpty else {
            return
        }
        self.update(for: peerId) { items in
            for entry in newItems.reversed() {
                let lowercased = entry.uniqueGift.slug.lowercased()
                if let index = items.firstIndex(where: { $0.slug.lowercased() == lowercased }) {
                    items[index].uniqueGift = entry.uniqueGift
                    items[index].pinnedToTop = entry.pinnedToTop
                } else {
                    items.insert(WardrobeGiftItem(uniqueGift: entry.uniqueGift, pinnedToTop: entry.pinnedToTop), at: 0)
                }
            }
        }
    }

    public func copyWardrobe(from sourcePeerId: PeerId, to targetPeerId: PeerId) {
        let sourceItems = self.items(for: sourcePeerId)
        guard !sourceItems.isEmpty else {
            return
        }
        let batch = sourceItems.map { ($0.uniqueGift, $0.pinnedToTop) }
        self.addBatch(batch, for: targetPeerId)
    }

    public func remove(slug: String, for peerId: PeerId) {
        let lowercased = slug.lowercased()
        self.update(for: peerId) { items in
            items.removeAll(where: { $0.slug.lowercased() == lowercased })
        }
    }

    public func togglePinned(slug: String, for peerId: PeerId) {
        let lowercased = slug.lowercased()
        self.update(for: peerId) { items in
            if let index = items.firstIndex(where: { $0.slug.lowercased() == lowercased }) {
                items[index].pinnedToTop.toggle()
            }
        }
    }

    public func moveToTop(slug: String, for peerId: PeerId) {
        let lowercased = slug.lowercased()
        self.update(for: peerId) { items in
            if let index = items.firstIndex(where: { $0.slug.lowercased() == lowercased }), index > 0 {
                let item = items.remove(at: index)
                items.insert(item, at: 0)
            }
        }
    }

    public func moveUp(slug: String, for peerId: PeerId) {
        let lowercased = slug.lowercased()
        self.update(for: peerId) { items in
            if let index = items.firstIndex(where: { $0.slug.lowercased() == lowercased }), index > 0 {
                items.swapAt(index, index - 1)
            }
        }
    }

    public func moveDown(slug: String, for peerId: PeerId) {
        let lowercased = slug.lowercased()
        self.update(for: peerId) { items in
            if let index = items.firstIndex(where: { $0.slug.lowercased() == lowercased }), index + 1 < items.count {
                items.swapAt(index, index + 1)
            }
        }
    }

    public func clear(for peerId: PeerId) {
        self.update(for: peerId) { items in
            items.removeAll()
        }
    }

    public func asProfileGifts(for peerId: PeerId, peerMap: [PeerId: EnginePeer] = [:]) -> [ProfileGiftsContext.State.StarGift] {
        let items = self.visibleFakeGifts(for: peerId)
        let pinned = items.filter { $0.pinnedToTop }
        let unpinned = items.filter { !$0.pinnedToTop }
        return (pinned + unpinned).map { item in
            let fromPeer: EnginePeer?
            if item.nameHidden {
                fromPeer = nil
            } else if let senderId = item.senderPeerId {
                fromPeer = peerMap[PeerId(senderId)]
            } else {
                fromPeer = nil
            }
            return ProfileGiftsContext.State.StarGift(
                gift: .unique(item.uniqueGift.withVisualOwner(peerId)),
                reference: nil,
                fromPeer: fromPeer,
                date: item.addedAt,
                text: item.message,
                entities: item.entities,
                nameHidden: item.nameHidden,
                savedToProfile: true,
                pinnedToTop: item.pinnedToTop,
                convertStars: nil,
                canUpgrade: false,
                canExportDate: nil,
                upgradeStars: nil,
                transferStars: nil,
                canTransferDate: nil,
                canResaleDate: nil,
                collectionIds: nil,
                prepaidUpgradeHash: nil,
                upgradeSeparate: false,
                dropOriginalDetailsStars: nil,
                number: item.uniqueGift.number,
                isRefunded: false,
                canCraftAt: nil
            )
        }
    }

    public static func parseSlugs(from rawInput: String) -> [String] {
        let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",;"))
        let tokens = rawInput.components(separatedBy: separators)
        var result: [String] = []
        var seen = Set<String>()
        for rawToken in tokens {
            var token = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
            if token.isEmpty {
                continue
            }
            if let range = token.range(of: "t.me/nft/", options: .caseInsensitive) {
                token = String(token[range.upperBound...])
            } else if let range = token.range(of: "telegram.me/nft/", options: .caseInsensitive) {
                token = String(token[range.upperBound...])
            }
            if let queryIdx = token.firstIndex(of: "?") {
                token = String(token[..<queryIdx])
            }
            if let hashIdx = token.firstIndex(of: "#") {
                token = String(token[..<hashIdx])
            }
            token = token.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if !token.isEmpty && token.contains("-") {
                let key = token.lowercased()
                if !seen.contains(key) {
                    seen.insert(key)
                    result.append(token)
                }
            }
        }
        return result
    }

    public static func parseUsername(from rawInput: String) -> String? {
        var token = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if token.isEmpty || token.contains(" ") || token.contains("\n") {
            return nil
        }
        let lower = token.lowercased()
        if lower.contains("t.me/nft/") || lower.contains("telegram.me/nft/") {
            return nil
        }
        if let range = token.range(of: "t.me/", options: .caseInsensitive) {
            token = String(token[range.upperBound...])
        } else if let range = token.range(of: "telegram.me/", options: .caseInsensitive) {
            token = String(token[range.upperBound...])
        }
        if token.hasPrefix("@") {
            token = String(token.dropFirst())
        }
        if let queryIdx = token.firstIndex(of: "?") {
            token = String(token[..<queryIdx])
        }
        if let slashIdx = token.firstIndex(of: "/") {
            token = String(token[..<slashIdx])
        }
        token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if token.isEmpty || token.contains("-") {
            return nil
        }
        return token
    }

    private func update(for peerId: PeerId, _ transform: (inout [WardrobeGiftItem]) -> Void) {
        let key = peerId.toInt64()
        self.lock.lock()
        var updatedMap = self.itemsByPeer
        var currentList = updatedMap[key] ?? []
        let previousList = currentList
        transform(&currentList)
        let changed = currentList != previousList
        if changed {
            if currentList.isEmpty {
                updatedMap.removeValue(forKey: key)
            } else {
                updatedMap[key] = currentList
            }
            self.itemsByPeer = updatedMap
            if let data = try? JSONEncoder().encode(updatedMap) {
                UserDefaults.standard.set(data, forKey: Self.storageKey)
            }
        }
        self.lock.unlock()

        if changed {
            self.itemsPromise.set(updatedMap)
        }
    }
}


public struct VisualSentGift: Equatable, Codable {
    private enum CodingKeys: String, CodingKey {
        case id
        case gift
        case date
        case text
        case hideName
        case fromPeerId
        case isHidden
        case targetPeerId
    }

    public let id: Int64
    public let gift: StarGift.Gift
    public let date: Int32
    public let text: String?
    public let hideName: Bool
    public let fromPeerId: Int64?
    public var isHidden: Bool
    public var targetPeerId: Int64?

    public var stableId: String {
        return "sent:\(self.id)"
    }

    public init(gift: StarGift.Gift, text: String?, hideName: Bool, fromPeerId: Int64? = nil, isHidden: Bool = false, targetPeerId: Int64? = nil) {
        self.id = Int64.random(in: 1 ..< Int64.max)
        self.gift = gift
        self.date = Int32(Date().timeIntervalSince1970)
        self.text = text
        self.hideName = hideName
        self.fromPeerId = fromPeerId
        self.isHidden = isHidden
        self.targetPeerId = targetPeerId
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(Int64.self, forKey: .id)
        self.gift = try container.decode(StarGift.Gift.self, forKey: .gift)
        self.date = try container.decode(Int32.self, forKey: .date)
        self.text = try container.decodeIfPresent(String.self, forKey: .text)
        self.hideName = try container.decodeIfPresent(Bool.self, forKey: .hideName) ?? false
        self.fromPeerId = try container.decodeIfPresent(Int64.self, forKey: .fromPeerId)
        self.isHidden = try container.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        self.targetPeerId = try container.decodeIfPresent(Int64.self, forKey: .targetPeerId)
    }
}

public final class VisualSentGiftStorage {
    public static let shared = VisualSentGiftStorage()

    private static let storageKey = "customLauncher.visualSentGifts.v1"

    private let lock = NSLock()
    private var itemsByPeer: [Int64: [VisualSentGift]]
    private let itemsPromise: ValuePromise<[Int64: [VisualSentGift]]>

    private init() {
        var loaded: [Int64: [VisualSentGift]] = [:]
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([Int64: [VisualSentGift]].self, from: data) {
            loaded = decoded
        }
        self.itemsByPeer = loaded
        self.itemsPromise = ValuePromise(loaded, ignoreRepeated: true)
    }

    public var signal: Signal<[Int64: [VisualSentGift]], NoError> {
        return combineLatest(self.itemsPromise.get(), GhostLicenseManager.shared.stateSignal)
        |> map { items, licenseState in
            if case let .unlocked(_, _, _, _, mask) = licenseState,
               (mask & GhostLicenseManager.FeatureBits.visualGiftSending) != 0 {
                return items
            }
            return [:]
        }
    }

    public func items(for peerId: PeerId) -> [VisualSentGift] {
        guard (GhostLicenseManager.shared.activeFeaturesMask & GhostLicenseManager.FeatureBits.visualGiftSending) != 0 else {
            return []
        }
        self.lock.lock()
        let value = self.itemsByPeer[peerId.toInt64()] ?? []
        self.lock.unlock()
        return value
    }

    public func visibleItems(for peerId: PeerId) -> [VisualSentGift] {
        return self.items(for: peerId).filter { !$0.isHidden }
    }

    public func allItems() -> [(peerId: Int64, item: VisualSentGift)] {
        guard (GhostLicenseManager.shared.activeFeaturesMask & GhostLicenseManager.FeatureBits.visualGiftSending) != 0 else {
            return []
        }
        self.lock.lock()
        let snapshot = self.itemsByPeer
        self.lock.unlock()
        var result: [(peerId: Int64, item: VisualSentGift)] = []
        for (peerId, list) in snapshot {
            for item in list {
                result.append((peerId, item))
            }
        }
        return result
    }

    public func setHidden(id: Int64, isHidden: Bool) {
        self.lock.lock()
        var updated = self.itemsByPeer
        var changed = false
        for (peerKey, var list) in updated {
            if let index = list.firstIndex(where: { $0.id == id }) {
                list[index].isHidden = isHidden
                updated[peerKey] = list
                changed = true
                break
            }
        }
        if changed {
            self.itemsByPeer = updated
            if let data = try? JSONEncoder().encode(updated) {
                UserDefaults.standard.set(data, forKey: Self.storageKey)
            }
        }
        self.lock.unlock()
        if changed {
            self.itemsPromise.set(updated)
        }
    }

    public func showAllHidden() {
        self.lock.lock()
        var updated = self.itemsByPeer
        var changed = false
        for (peerKey, var list) in updated {
            var listChanged = false
            for idx in 0 ..< list.count where list[idx].isHidden {
                list[idx].isHidden = false
                listChanged = true
            }
            if listChanged {
                updated[peerKey] = list
                changed = true
            }
        }
        if changed {
            self.itemsByPeer = updated
            if let data = try? JSONEncoder().encode(updated) {
                UserDefaults.standard.set(data, forKey: Self.storageKey)
            }
        }
        self.lock.unlock()
        if changed {
            self.itemsPromise.set(updated)
        }
    }

    public func add(gift: StarGift.Gift, text: String?, hideName: Bool, fromPeerId: PeerId? = nil, for peerId: PeerId) {
        self.lock.lock()
        var updated = self.itemsByPeer
        var list = updated[peerId.toInt64()] ?? []
        list.insert(VisualSentGift(gift: gift, text: text, hideName: hideName, fromPeerId: fromPeerId?.toInt64(), targetPeerId: peerId.toInt64()), at: 0)
        updated[peerId.toInt64()] = list
        self.itemsByPeer = updated
        if let data = try? JSONEncoder().encode(updated) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
        self.lock.unlock()
        self.itemsPromise.set(updated)
    }

    public func clear(for peerId: PeerId) {
        self.lock.lock()
        var updated = self.itemsByPeer
        updated.removeValue(forKey: peerId.toInt64())
        self.itemsByPeer = updated
        if let data = try? JSONEncoder().encode(updated) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
        self.lock.unlock()
        self.itemsPromise.set(updated)
    }

    public func asProfileGifts(for peerId: PeerId, peerMap: [PeerId: EnginePeer] = [:]) -> [ProfileGiftsContext.State.StarGift] {
        return self.visibleItems(for: peerId).map { item in
            let fromPeer: EnginePeer?
            if item.hideName {
                fromPeer = nil
            } else if let fromId = item.fromPeerId {
                fromPeer = peerMap[PeerId(fromId)]
            } else {
                fromPeer = nil
            }
            return ProfileGiftsContext.State.StarGift(
                gift: .generic(item.gift),
                reference: nil,
                fromPeer: fromPeer,
                date: item.date,
                text: item.text,
                entities: nil,
                nameHidden: item.hideName,
                savedToProfile: true,
                pinnedToTop: false,
                convertStars: nil,
                canUpgrade: false,
                canExportDate: nil,
                upgradeStars: nil,
                transferStars: nil,
                canTransferDate: nil,
                canResaleDate: nil,
                collectionIds: nil,
                prepaidUpgradeHash: nil,
                upgradeSeparate: false,
                dropOriginalDetailsStars: nil,
                number: nil,
                isRefunded: false,
                canCraftAt: nil
            )
        }
    }
}
