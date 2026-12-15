import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext
import UndoUI

private struct ChannelSubscribersUIState: Equatable {
    var usernameInput: String = ""
    var valueInput: String = ""
}

private final class ChannelSubscribersArguments {
    let updateUsername: (String) -> Void
    let updateValue: (String) -> Void
    let saveOverride: () -> Void
    let selectOverride: (String, String) -> Void
    let clearAll: () -> Void

    init(
        updateUsername: @escaping (String) -> Void,
        updateValue: @escaping (String) -> Void,
        saveOverride: @escaping () -> Void,
        selectOverride: @escaping (String, String) -> Void,
        clearAll: @escaping () -> Void
    ) {
        self.updateUsername = updateUsername
        self.updateValue = updateValue
        self.saveOverride = saveOverride
        self.selectOverride = selectOverride
        self.clearAll = clearAll
    }
}

private enum ChannelSubscribersSection: Int32 {
    case editor
    case list
}

private enum ChannelSubscribersEntry: ItemListNodeEntry {
    case editorHeader
    case usernameInput(String)
    case valueInput(String)
    case saveAction
    case editorFooter

    case listHeader
    case emptyPlaceholder
    case overrideItem(index: Int, username: String, value: String)
    case clearAll
    case listFooter

    var section: ItemListSectionId {
        switch self {
        case .editorHeader, .usernameInput, .valueInput, .saveAction, .editorFooter:
            return ChannelSubscribersSection.editor.rawValue
        case .listHeader, .emptyPlaceholder, .overrideItem, .clearAll, .listFooter:
            return ChannelSubscribersSection.list.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .editorHeader:
            return 0
        case .usernameInput:
            return 1
        case .valueInput:
            return 2
        case .saveAction:
            return 3
        case .editorFooter:
            return 4
        case .listHeader:
            return 5
        case .emptyPlaceholder:
            return 6
        case let .overrideItem(index, _, _):
            return 100 + Int32(index)
        case .clearAll:
            return 10000
        case .listFooter:
            return 10001
        }
    }

    static func < (lhs: ChannelSubscribersEntry, rhs: ChannelSubscribersEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! ChannelSubscribersArguments
        switch self {
        case .editorHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ПОДМЕНА ПОДПИСЧИКОВ ПО @USERNAME", sectionId: self.section)
        case let .usernameInput(text):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "Канал:", textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: text,
                placeholder: "@mychannel или t.me/mychannel",
                type: .regular(capitalization: false, autocorrection: false),
                returnKeyType: .next,
                spacing: 8.0,
                clearType: .onFocus,
                sectionId: self.section,
                textUpdated: { value in
                    arguments.updateUsername(value)
                },
                action: {}
            )
        case let .valueInput(text):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "Значение:", textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: text,
                placeholder: "-1, 666 или свой текст",
                type: .regular(capitalization: false, autocorrection: false),
                returnKeyType: .done,
                spacing: 8.0,
                clearType: .onFocus,
                maxLength: 48,
                sectionId: self.section,
                textUpdated: { value in
                    arguments.updateValue(value)
                },
                action: {
                    arguments.saveOverride()
                }
            )
        case .saveAction:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Применить для канала", kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.saveOverride()
            })
        case .editorFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Если ввести число (например -1 или 666), оно автоматически подставится с подписью «подписчик(ов)». Если ввести текст (например «666 душ») — отобразится как есть. Работает визуально только у вас."), sectionId: self.section)
        case .listHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "АКТИВНЫЕ КАНАЛЫ", sectionId: self.section)
        case .emptyPlaceholder:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Пока нет настроенных каналов."), sectionId: self.section)
        case let .overrideItem(_, username, value):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "@\(username)", label: value, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: {
                arguments.selectOverride(username, value)
            })
        case .clearAll:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Сбросить все каналы", kind: .destructive, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.clearAll()
            })
        case .listFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Нажмите на канал в списке, чтобы изменить значение или вернуть реальное число подписчиков."), sectionId: self.section)
        }
    }
}

private func channelSubscribersEntries(uiState: ChannelSubscribersUIState, overrides: [String: String]) -> [ChannelSubscribersEntry] {
    var entries: [ChannelSubscribersEntry] = []

    entries.append(.editorHeader)
    entries.append(.usernameInput(uiState.usernameInput))
    entries.append(.valueInput(uiState.valueInput))
    entries.append(.saveAction)
    entries.append(.editorFooter)

    entries.append(.listHeader)
    let sortedKeys = overrides.keys.sorted()
    if sortedKeys.isEmpty {
        entries.append(.emptyPlaceholder)
    } else {
        for (index, key) in sortedKeys.enumerated() {
            if let value = overrides[key] {
                entries.append(.overrideItem(index: index, username: key, value: value))
            }
        }
        entries.append(.clearAll)
    }
    entries.append(.listFooter)

    return entries
}

public func channelSubscribersOverrideController(context: AccountContext) -> ViewController {
    let uiStateValue = ValuePromise(ChannelSubscribersUIState(), ignoreRepeated: true)
    let currentUIState = Atomic<ChannelSubscribersUIState>(value: ChannelSubscribersUIState())

    var presentControllerImpl: ((ViewController) -> Void)?

    let updateUIState: ((inout ChannelSubscribersUIState) -> Void) -> Void = { transform in
        let updated = currentUIState.modify { state in
            var copy = state
            transform(&copy)
            return copy
        }
        uiStateValue.set(updated)
    }

    let arguments = ChannelSubscribersArguments(
        updateUsername: { value in
            updateUIState { $0.usernameInput = value }
        },
        updateValue: { value in
            updateUIState { $0.valueInput = value }
        },
        saveOverride: {
            let state = currentUIState.with { $0 }
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            guard let username = CustomLauncherSettings.normalizeUsername(state.usernameInput) else {
                presentControllerImpl?(textAlertController(context: context, title: nil, text: "Введите корректный @username канала, например @mychannel", actions: [
                    TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                ]))
                return
            }
            let value = state.valueInput.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else {
                presentControllerImpl?(textAlertController(context: context, title: nil, text: "Введите значение подписчиков (например -1 или 666).", actions: [
                    TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                ]))
                return
            }

            CustomLauncherSettings.shared.update { settings in
                settings.channelSubscribersOverrides[username] = value
            }
            updateUIState {
                $0.usernameInput = ""
                $0.valueInput = ""
            }
            presentControllerImpl?(UndoOverlayController(
                presentationData: presentationData,
                content: .info(title: nil, text: "Для @\(username) установлено: \(value)", timeout: 3.0, customUndoText: nil),
                elevatedLayout: false,
                action: { _ in return false }
            ))
        },
        selectOverride: { username, value in
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            presentControllerImpl?(textAlertController(
                context: context,
                title: "@\(username)",
                text: "Текущее значение: \(value)",
                actions: [
                    TextAlertAction(type: .defaultAction, title: "Изменить в полях выше", action: {
                        updateUIState {
                            $0.usernameInput = "@\(username)"
                            $0.valueInput = value
                        }
                    }),
                    TextAlertAction(type: .destructiveAction, title: "Удалить подмену", action: {
                        CustomLauncherSettings.shared.update { settings in
                            settings.channelSubscribersOverrides.removeValue(forKey: username)
                        }
                    }),
                    TextAlertAction(type: .genericAction, title: presentationData.strings.Common_Cancel, action: {})
                ],
                actionLayout: .vertical
            ))
        },
        clearAll: {
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            presentControllerImpl?(textAlertController(
                context: context,
                title: "Сбросить все каналы?",
                text: "Подписчики во всех каналах снова станут настоящими.",
                actions: [
                    TextAlertAction(type: .genericAction, title: presentationData.strings.Common_Cancel, action: {}),
                    TextAlertAction(type: .destructiveAction, title: "Сбросить", action: {
                        CustomLauncherSettings.shared.update { settings in
                            settings.channelSubscribersOverrides.removeAll()
                        }
                    })
                ]
            ))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        uiStateValue.get(),
        CustomLauncherSettings.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, uiState, settingsState -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let controllerState = ItemListControllerState(
            presentationData: ItemListPresentationData(presentationData),
            title: .text("Подписчики каналов"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: ItemListPresentationData(presentationData),
            entries: channelSubscribersEntries(uiState: uiState, overrides: settingsState.channelSubscribersOverrides),
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    presentControllerImpl = { [weak controller] target in
        controller?.present(target, in: .window(.root))
    }
    return controller
}
