import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext

private final class CustomLauncherSettingsArguments {
    let refreshLicense: () -> Void
    let openSalesBot: () -> Void
    let openGiftWardrobe: () -> Void
    let openChannelSubscribers: () -> Void
    let openCustomStars: () -> Void
    let openCustomPremium: () -> Void
    let updateHideOnline: (Bool) -> Void
    let updateDontMarkRead: (Bool) -> Void
    let updateHideTyping: (Bool) -> Void
    let updateAnonymousStories: (Bool) -> Void
    let updateAntiDelete: (Bool) -> Void
    let updateBypassCopyProtection: (Bool) -> Void
    let updateShowSeconds: (Bool) -> Void
    let updateVisualGiftSending: (Bool) -> Void
    let updateCustomStatusEnabled: (Bool) -> Void
    let updateCustomStatusText: (String) -> Void

    init(
        refreshLicense: @escaping () -> Void,
        openSalesBot: @escaping () -> Void,
        openGiftWardrobe: @escaping () -> Void,
        openChannelSubscribers: @escaping () -> Void,
        openCustomStars: @escaping () -> Void,
        openCustomPremium: @escaping () -> Void,
        updateHideOnline: @escaping (Bool) -> Void,
        updateDontMarkRead: @escaping (Bool) -> Void,
        updateHideTyping: @escaping (Bool) -> Void,
        updateAnonymousStories: @escaping (Bool) -> Void,
        updateAntiDelete: @escaping (Bool) -> Void,
        updateBypassCopyProtection: @escaping (Bool) -> Void,
        updateShowSeconds: @escaping (Bool) -> Void,
        updateVisualGiftSending: @escaping (Bool) -> Void,
        updateCustomStatusEnabled: @escaping (Bool) -> Void,
        updateCustomStatusText: @escaping (String) -> Void
    ) {
        self.refreshLicense = refreshLicense
        self.openSalesBot = openSalesBot
        self.openGiftWardrobe = openGiftWardrobe
        self.openChannelSubscribers = openChannelSubscribers
        self.openCustomStars = openCustomStars
        self.openCustomPremium = openCustomPremium
        self.updateHideOnline = updateHideOnline
        self.updateDontMarkRead = updateDontMarkRead
        self.updateHideTyping = updateHideTyping
        self.updateAnonymousStories = updateAnonymousStories
        self.updateAntiDelete = updateAntiDelete
        self.updateBypassCopyProtection = updateBypassCopyProtection
        self.updateShowSeconds = updateShowSeconds
        self.updateVisualGiftSending = updateVisualGiftSending
        self.updateCustomStatusEnabled = updateCustomStatusEnabled
        self.updateCustomStatusText = updateCustomStatusText
    }
}

private enum CustomLauncherSettingsSection: Int32 {
    case license
    case premium
    case wardrobe
    case ghost
    case features
    case customStatus
    case accounts
}

private enum CustomLauncherSettingsEntry: ItemListNodeEntry {
    case licenseHeader
    case licenseInfo(text: String)
    case licenseRefresh
    case licenseOpenBot

    case premiumHeader
    case premiumItem(enabled: Bool)
    case premiumFooter

    case wardrobeHeader
    case wardrobeItem(enabled: Bool, count: Int)
    case wardrobeFooter

    case ghostHeader
    case hideOnline(Bool)
    case dontMarkRead(Bool)
    case hideTyping(Bool)
    case anonymousStories(Bool)
    case ghostFooter

    case featuresHeader
    case antiDelete(Bool)
    case bypassCopyProtection(Bool)
    case showSeconds(Bool)
    case visualGiftSending(Bool)
    case featuresFooter

    case customStatusHeader
    case customStatusEnabled(Bool)
    case customStatusText(String)
    case channelSubscribers(count: Int)
    case customStars(enabled: Bool)
    case customStatusFooter

    case accountsHeader
    case accountsLimitInfo
    case accountsFooter

    var section: ItemListSectionId {
        switch self {
        case .licenseHeader, .licenseInfo, .licenseRefresh, .licenseOpenBot:
            return CustomLauncherSettingsSection.license.rawValue
        case .premiumHeader, .premiumItem, .premiumFooter:
            return CustomLauncherSettingsSection.premium.rawValue
        case .wardrobeHeader, .wardrobeItem, .wardrobeFooter:
            return CustomLauncherSettingsSection.wardrobe.rawValue
        case .ghostHeader, .hideOnline, .dontMarkRead, .hideTyping, .anonymousStories, .ghostFooter:
            return CustomLauncherSettingsSection.ghost.rawValue
        case .featuresHeader, .antiDelete, .bypassCopyProtection, .showSeconds, .visualGiftSending, .featuresFooter:
            return CustomLauncherSettingsSection.features.rawValue
        case .customStatusHeader, .customStatusEnabled, .customStatusText, .channelSubscribers, .customStars, .customStatusFooter:
            return CustomLauncherSettingsSection.customStatus.rawValue
        case .accountsHeader, .accountsLimitInfo, .accountsFooter:
            return CustomLauncherSettingsSection.accounts.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .licenseHeader:
            return 0
        case .licenseInfo:
            return 1
        case .licenseRefresh:
            return 2
        case .licenseOpenBot:
            return 3
        case .premiumHeader:
            return 100
        case .premiumItem:
            return 101
        case .premiumFooter:
            return 102
        case .wardrobeHeader:
            return 4
        case .wardrobeItem:
            return 5
        case .wardrobeFooter:
            return 6
        case .ghostHeader:
            return 7
        case .hideOnline:
            return 8
        case .dontMarkRead:
            return 9
        case .hideTyping:
            return 10
        case .anonymousStories:
            return 11
        case .ghostFooter:
            return 12
        case .featuresHeader:
            return 13
        case .antiDelete:
            return 14
        case .bypassCopyProtection:
            return 15
        case .showSeconds:
            return 16
        case .visualGiftSending:
            return 17
        case .featuresFooter:
            return 18
        case .customStatusHeader:
            return 19
        case .customStatusEnabled:
            return 20
        case .customStatusText:
            return 21
        case .channelSubscribers:
            return 22
        case .customStars:
            return 23
        case .customStatusFooter:
            return 24
        case .accountsHeader:
            return 25
        case .accountsLimitInfo:
            return 26
        case .accountsFooter:
            return 27
        }
    }

    static func < (lhs: CustomLauncherSettingsEntry, rhs: CustomLauncherSettingsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! CustomLauncherSettingsArguments
        switch self {
        case .licenseHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ПОДПИСКА GHOSTGRAM", sectionId: self.section)
        case let .licenseInfo(text):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Лицензия", label: text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: nil)
        case .licenseRefresh:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Обновить статус подписки", kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.refreshLicense()
            })
        case .licenseOpenBot:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Продлить / Сбросить в боте", kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.openSalesBot()
            })
        case .premiumHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "TELEGRAM PREMIUM", sectionId: self.section)
        case let .premiumItem(enabled):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Telegram Premium", label: enabled ? "Вкл" : "Выкл", sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: {
                arguments.openCustomPremium()
            })
        case .premiumFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Значок Premium, любые кастомные эмодзи и реакции, эмодзи-статус, цвет имени/профиля, эксклюзивные иконки приложения и отключение рекламы."), sectionId: self.section)
        case .wardrobeHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ВИЗУАЛЬНЫЕ ПОДАРКИ", sectionId: self.section)
        case let .wardrobeItem(enabled, count):
            let statusLabel = enabled ? "Вкл (\(count))" : (count > 0 ? "\(count)" : "Выкл")
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Визуальные подарки", label: statusLabel, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: {
                arguments.openGiftWardrobe()
            })
        case .wardrobeFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Визуальное добавление подарков в профиль: добавляйте по ссылке t.me/nft/... или прямо из чужих профилей."), sectionId: self.section)
        case .ghostHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "РЕЖИМ ПРИЗРАКА", sectionId: self.section)
        case let .hideOnline(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Не светить онлайн", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateHideOnline(value)
            })
        case let .dontMarkRead(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Не читать сообщения", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateDontMarkRead(value)
            })
        case let .hideTyping(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Скрывать «печатает...»", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateHideTyping(value)
            })
        case let .anonymousStories(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Анонимный просмотр историй", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateAnonymousStories(value)
            })
        case .ghostFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Клиент не отправляет на сервер статус «в сети», отметки о прочтении, статус набора текста и просмотры историй."), sectionId: self.section)
        case .featuresHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ФИШКИ И СООБЩЕНИЯ", sectionId: self.section)
        case let .antiDelete(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Антиудаление сообщений", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateAntiDelete(value)
            })
        case let .bypassCopyProtection(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Обход запрета копирования", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateBypassCopyProtection(value)
            })
        case let .showSeconds(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Секунды во времени сообщений", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateShowSeconds(value)
            })
        case let .visualGiftSending(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Визуальная отправка подарков", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateVisualGiftSending(value)
            })
        case .featuresFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Антиудаление сохраняет удалённые собеседником сообщения локально. Обход копирования разблокирует копирование и пересылку в защищённых чатах. Визуальная отправка: при «отправке» подарка звёзды не списываются, подарок лишь отображается в профиле получателя на вашем устройстве."), sectionId: self.section)
        case .customStatusHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "КАСТОМНЫЙ СТАТУС", sectionId: self.section)
        case let .customStatusEnabled(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Заменять текст статуса", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateCustomStatusEnabled(value)
            })
        case let .customStatusText(text):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "Текст:", textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: text,
                placeholder: "Например: котик",
                type: .regular(capitalization: false, autocorrection: false),
                returnKeyType: .done,
                spacing: 8.0,
                clearType: .onFocus,
                maxLength: 64,
                sectionId: self.section,
                textUpdated: { updatedText in
                    arguments.updateCustomStatusText(updatedText)
                },
                action: {}
            )
        case let .channelSubscribers(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Подписчики каналов", label: count > 0 ? "\(count)" : "Выкл", sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: {
                arguments.openChannelSubscribers()
            })
        case let .customStars(enabled):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Визуальные звёзды", label: enabled ? "Вкл" : "Выкл", sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: {
                arguments.openCustomStars()
            })
        case .customStatusFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("В интерфейсе вместо «в сети» и «был(а) недавно» будет отображаться ваш текст. Видно локально в этом клиенте."), sectionId: self.section)
        case .accountsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "АККАУНТЫ", sectionId: self.section)
        case .accountsLimitInfo:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Максимум аккаунтов", label: "999", sectionId: self.section, style: .blocks, disclosureStyle: .none, action: nil)
        case .accountsFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Ограничение на добавление аккаунтов увеличено до 999."), sectionId: self.section)
        }
    }
}

private func formatLicenseInfo(_ licenseState: GhostLicenseState) -> String {
    switch licenseState {
    case let .unlocked(keyMask, plan, expiresAt, isOfflineGrace, _):
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yyyy"
        let dateStr = formatter.string(from: Date(timeIntervalSince1970: TimeInterval(expiresAt)))
        let offlineSuffix = isOfflineGrace ? " (Офлайн-режим)" : ""
        return "\(keyMask) • \(plan) • до \(dateStr)\(offlineSuffix)"
    case .locked:
        return "Не активна"
    }
}

private func customLauncherSettingsEntries(state: CustomLauncherSettingsState, wardrobeCount: Int, licenseState: GhostLicenseState) -> [CustomLauncherSettingsEntry] {
    var entries: [CustomLauncherSettingsEntry] = []

    entries.append(.licenseHeader)
    entries.append(.licenseInfo(text: formatLicenseInfo(licenseState)))
    entries.append(.licenseRefresh)
    entries.append(.licenseOpenBot)

    entries.append(.premiumHeader)
    entries.append(.premiumItem(enabled: state.customPremiumEnabled))
    entries.append(.premiumFooter)

    entries.append(.wardrobeHeader)
    entries.append(.wardrobeItem(enabled: state.giftWardrobeEnabled, count: wardrobeCount))
    entries.append(.wardrobeFooter)

    entries.append(.ghostHeader)
    entries.append(.hideOnline(state.hideOnlineStatus))
    entries.append(.dontMarkRead(state.dontMarkRead))
    entries.append(.hideTyping(state.hideTypingStatus))
    entries.append(.anonymousStories(state.anonymousStories))
    entries.append(.ghostFooter)

    entries.append(.featuresHeader)
    entries.append(.antiDelete(state.antiDeleteMessages))
    entries.append(.bypassCopyProtection(state.bypassCopyProtection))
    entries.append(.showSeconds(state.showSecondsInTimestamps))
    entries.append(.visualGiftSending(state.visualGiftSending))
    entries.append(.featuresFooter)

    entries.append(.customStatusHeader)
    entries.append(.customStatusEnabled(state.customStatusEnabled))
    entries.append(.customStatusText(state.customStatusText))
    entries.append(.channelSubscribers(count: state.channelSubscribersOverrides.count))
    entries.append(.customStars(enabled: state.customStarsBalanceEnabled || state.customStarRatingEnabled))
    entries.append(.customStatusFooter)

    entries.append(.accountsHeader)
    entries.append(.accountsLimitInfo)
    entries.append(.accountsFooter)

    return entries
}

public func customLauncherSettingsController(context: AccountContext) -> ViewController {
    var pushControllerImpl: ((ViewController) -> Void)?

    let arguments = CustomLauncherSettingsArguments(
        refreshLicense: {
            GhostLicenseManager.shared.refreshIfNeeded(force: true)
        },
        openSalesBot: {
            context.sharedContext.applicationBindings.openUrl(GhostLicenseManager.salesBotURL.absoluteString)
        },
        openGiftWardrobe: {
            pushControllerImpl?(giftWardrobeController(context: context))
        },
        openChannelSubscribers: {
            pushControllerImpl?(channelSubscribersOverrideController(context: context))
        },
        openCustomStars: {
            pushControllerImpl?(customStarsSettingsController(context: context))
        },
        openCustomPremium: {
            pushControllerImpl?(customPremiumSettingsController(context: context))
        },
        updateHideOnline: { value in
            CustomLauncherSettings.shared.update { $0.hideOnlineStatus = value }
        },
        updateDontMarkRead: { value in
            CustomLauncherSettings.shared.update { $0.dontMarkRead = value }
        },
        updateHideTyping: { value in
            CustomLauncherSettings.shared.update { $0.hideTypingStatus = value }
        },
        updateAnonymousStories: { value in
            CustomLauncherSettings.shared.update { $0.anonymousStories = value }
        },
        updateAntiDelete: { value in
            CustomLauncherSettings.shared.update { $0.antiDeleteMessages = value }
        },
        updateBypassCopyProtection: { value in
            CustomLauncherSettings.shared.update { $0.bypassCopyProtection = value }
        },
        updateShowSeconds: { value in
            CustomLauncherSettings.shared.update { $0.showSecondsInTimestamps = value }
        },
        updateVisualGiftSending: { value in
            CustomLauncherSettings.shared.update { $0.visualGiftSending = value }
        },
        updateCustomStatusEnabled: { value in
            CustomLauncherSettings.shared.update { $0.customStatusEnabled = value }
        },
        updateCustomStatusText: { value in
            CustomLauncherSettings.shared.update { $0.customStatusText = value }
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        CustomLauncherSettings.shared.signal,
        GiftWardrobeStorage.shared.signal,
        GiftWardrobeStorage.shared.targetSignal,
        GhostLicenseManager.shared.stateSignal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settingsState, wardrobeMap, _, licenseState -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let targetPeerId = GiftWardrobeStorage.shared.effectiveTargetPeerId(default: context.account.peerId)
        let wardrobeCount = wardrobeMap[targetPeerId.toInt64()]?.count ?? 0
        let controllerState = ItemListControllerState(
            presentationData: ItemListPresentationData(presentationData),
            title: .text("Мод / Призрак"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: ItemListPresentationData(presentationData),
            entries: customLauncherSettingsEntries(state: settingsState, wardrobeCount: wardrobeCount, licenseState: licenseState),
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    pushControllerImpl = { [weak controller] target in
        controller?.push(target)
    }
    return controller
}

private final class CustomPremiumSettingsArguments {
    let toggleEnabled: (Bool) -> Void
    let resetOverlay: () -> Void

    init(toggleEnabled: @escaping (Bool) -> Void, resetOverlay: @escaping () -> Void) {
        self.toggleEnabled = toggleEnabled
        self.resetOverlay = resetOverlay
    }
}

private enum CustomPremiumSettingsSection: Int32 {
    case main
    case actions
}

private enum CustomPremiumSettingsEntry: ItemListNodeEntry {
    case mainHeader
    case enabled(Bool)
    case mainFooter
    case resetStyling

    var section: ItemListSectionId {
        switch self {
        case .mainHeader, .enabled, .mainFooter:
            return CustomPremiumSettingsSection.main.rawValue
        case .resetStyling:
            return CustomPremiumSettingsSection.actions.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .mainHeader:
            return 0
        case .enabled:
            return 1
        case .mainFooter:
            return 2
        case .resetStyling:
            return 3
        }
    }

    static func < (lhs: CustomPremiumSettingsEntry, rhs: CustomPremiumSettingsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! CustomPremiumSettingsArguments
        switch self {
        case .mainHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "TELEGRAM PREMIUM", sectionId: self.section)
        case let .enabled(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Активировать Telegram Premium", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.toggleEnabled(value)
            })
        case .mainFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Включает значок Premium, разблокирует установку любого эмодзи-статуса, отправку кастомных эмодзи и реакций, выбор цвета имени и профиля, эксклюзивные иконки приложения и отключает рекламу в каналах. При выключении аккаунт мгновенно возвращается к реальному состоянию."), sectionId: self.section)
        case .resetStyling:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Сбросить оформление профиля", kind: .destructive, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.resetOverlay()
            })
        }
    }
}

public func customPremiumSettingsController(context: AccountContext) -> ViewController {
    let arguments = CustomPremiumSettingsArguments(
        toggleEnabled: { value in
            CustomLauncherSettings.shared.update { $0.customPremiumEnabled = value }
        },
        resetOverlay: {
            GhostAccountStore.shared.clearPremiumOverlay(for: context.account.peerId)
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        CustomLauncherSettings.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settingsState -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let entries: [CustomPremiumSettingsEntry] = [
            .mainHeader,
            .enabled(settingsState.customPremiumEnabled),
            .mainFooter,
            .resetStyling
        ]
        let controllerState = ItemListControllerState(
            presentationData: ItemListPresentationData(presentationData),
            title: .text("Telegram Premium"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: ItemListPresentationData(presentationData),
            entries: entries,
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    return ItemListController(context: context, state: signal)
}
