import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext

private final class CustomStarsSettingsArguments {
    let updateBalanceEnabled: (Bool) -> Void
    let updateBalanceValue: (String) -> Void
    let updateRatingEnabled: (Bool) -> Void
    let updateRatingLevel: (String) -> Void
    let updateRatingStars: (String) -> Void

    init(
        updateBalanceEnabled: @escaping (Bool) -> Void,
        updateBalanceValue: @escaping (String) -> Void,
        updateRatingEnabled: @escaping (Bool) -> Void,
        updateRatingLevel: @escaping (String) -> Void,
        updateRatingStars: @escaping (String) -> Void
    ) {
        self.updateBalanceEnabled = updateBalanceEnabled
        self.updateBalanceValue = updateBalanceValue
        self.updateRatingEnabled = updateRatingEnabled
        self.updateRatingLevel = updateRatingLevel
        self.updateRatingStars = updateRatingStars
    }
}

private enum CustomStarsSettingsSection: Int32 {
    case balance
    case rating
}

private enum CustomStarsSettingsEntry: ItemListNodeEntry {
    case balanceHeader
    case balanceEnabled(Bool)
    case balanceAmount(String)
    case balanceFooter

    case ratingHeader
    case ratingEnabled(Bool)
    case ratingLevel(String)
    case ratingStars(String)
    case ratingFooter

    var section: ItemListSectionId {
        switch self {
        case .balanceHeader, .balanceEnabled, .balanceAmount, .balanceFooter:
            return CustomStarsSettingsSection.balance.rawValue
        case .ratingHeader, .ratingEnabled, .ratingLevel, .ratingStars, .ratingFooter:
            return CustomStarsSettingsSection.rating.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .balanceHeader:
            return 0
        case .balanceEnabled:
            return 1
        case .balanceAmount:
            return 2
        case .balanceFooter:
            return 3
        case .ratingHeader:
            return 4
        case .ratingEnabled:
            return 5
        case .ratingLevel:
            return 6
        case .ratingStars:
            return 7
        case .ratingFooter:
            return 8
        }
    }

    static func < (lhs: CustomStarsSettingsEntry, rhs: CustomStarsSettingsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! CustomStarsSettingsArguments
        switch self {
        case .balanceHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "БАЛАНС «МОИ ЗВЁЗДЫ»", sectionId: self.section)
        case let .balanceEnabled(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Заменять баланс звёзд", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateBalanceEnabled(value)
            })
        case let .balanceAmount(text):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "Баланс:", textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: text,
                placeholder: "Например: 100000",
                type: .number,
                returnKeyType: .done,
                spacing: 8.0,
                clearType: .onFocus,
                maxLength: 15,
                sectionId: self.section,
                textUpdated: { updatedText in
                    arguments.updateBalanceValue(updatedText)
                },
                action: {}
            )
        case .balanceFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Отображается в Настройках («Мои звёзды») и на экране баланса. Звёзды расходуются на звёздные реакции, дарение звёзд и подарки, повышая рейтинг профиля."), sectionId: self.section)
        case .ratingHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ЗВЁЗДЫ И УРОВЕНЬ В ПРОФИЛЕ", sectionId: self.section)
        case let .ratingEnabled(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Показывать уровень в профиле", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateRatingEnabled(value)
            })
        case let .ratingLevel(text):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "Уровень:", textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: text,
                placeholder: "Например: 10 или -1",
                type: .regular(capitalization: false, autocorrection: false),
                returnKeyType: .next,
                spacing: 8.0,
                clearType: .onFocus,
                maxLength: 8,
                sectionId: self.section,
                textUpdated: { updatedText in
                    arguments.updateRatingLevel(updatedText)
                },
                action: {}
            )
        case let .ratingStars(text):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "Звёзд:", textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: text,
                placeholder: "Например: 10500",
                type: .regular(capitalization: false, autocorrection: false),
                returnKeyType: .done,
                spacing: 8.0,
                clearType: .onFocus,
                maxLength: 12,
                sectionId: self.section,
                textUpdated: { updatedText in
                    arguments.updateRatingStars(updatedText)
                },
                action: {}
            )
        case .ratingFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Показывает значок уровня со звездой в твоём профиле (и при нажатии на него — карточку с количеством звёзд). Видно только тебе."), sectionId: self.section)
        }
    }
}

private func customStarsSettingsEntries(
    state: CustomLauncherSettingsState,
    balanceText: String,
    levelText: String,
    starsText: String
) -> [CustomStarsSettingsEntry] {
    var entries: [CustomStarsSettingsEntry] = []

    entries.append(.balanceHeader)
    entries.append(.balanceEnabled(state.customStarsBalanceEnabled))
    entries.append(.balanceAmount(balanceText))
    entries.append(.balanceFooter)

    entries.append(.ratingHeader)
    entries.append(.ratingEnabled(state.customStarRatingEnabled))
    entries.append(.ratingLevel(levelText))
    entries.append(.ratingStars(starsText))
    entries.append(.ratingFooter)

    return entries
}

public func customStarsSettingsController(context: AccountContext) -> ViewController {
    let initial = CustomLauncherSettings.shared.current
    let accountBalance = GhostAccountStore.shared.starsBalance(for: context.account.peerId)
    let balanceInput = Atomic<String>(value: "\(accountBalance)")
    let levelInput = Atomic<String>(value: "\(initial.customStarRatingLevel)")
    let starsInput = Atomic<String>(value: "\(initial.customStarRatingStars)")
    let inputRefresh = ValuePromise<Int>(0, ignoreRepeated: false)
    let refreshCounter = Atomic<Int>(value: 0)

    let triggerRefresh: () -> Void = {
        let next = refreshCounter.modify { $0 + 1 }
        inputRefresh.set(next)
    }

    let arguments = CustomStarsSettingsArguments(
        updateBalanceEnabled: { value in
            CustomLauncherSettings.shared.update { $0.customStarsBalanceEnabled = value }
        },
        updateBalanceValue: { value in
            let _ = balanceInput.swap(value)
            let digits = value.filter { $0.isNumber }
            if let parsed = Int64(digits) {
                GhostAccountStore.shared.setStarsBalance(max(0, parsed), for: context.account.peerId)
            }
            triggerRefresh()
        },
        updateRatingEnabled: { value in
            CustomLauncherSettings.shared.update { $0.customStarRatingEnabled = value }
        },
        updateRatingLevel: { value in
            let _ = levelInput.swap(value)
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if let parsed = Int32(trimmed) {
                CustomLauncherSettings.shared.update { $0.customStarRatingLevel = parsed }
            }
            triggerRefresh()
        },
        updateRatingStars: { value in
            let _ = starsInput.swap(value)
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if let parsed = Int64(trimmed) {
                CustomLauncherSettings.shared.update { $0.customStarRatingStars = parsed }
            }
            triggerRefresh()
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        CustomLauncherSettings.shared.signal,
        inputRefresh.get()
    )
    |> deliverOnMainQueue
    |> map { presentationData, settingsState, _ -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let controllerState = ItemListControllerState(
            presentationData: ItemListPresentationData(presentationData),
            title: .text("Визуальные звёзды"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: ItemListPresentationData(presentationData),
            entries: customStarsSettingsEntries(
                state: settingsState,
                balanceText: balanceInput.with { $0 },
                levelText: levelInput.with { $0 },
                starsText: starsInput.with { $0 }
            ),
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    return ItemListController(context: context, state: signal)
}
