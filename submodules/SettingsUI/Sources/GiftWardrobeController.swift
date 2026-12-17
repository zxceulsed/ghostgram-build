import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext
import AccountUtils
import UndoUI
import GiftViewScreen

private struct GiftWardrobeUIState: Equatable {
    var inputText: String = ""
    var isLoading: Bool = false
}

private final class GiftWardrobeArguments {
    let selectTargetProfile: () -> Void
    let copyFromMainProfile: () -> Void
    let updateEnabled: (Bool) -> Void
    let updateHideReal: (Bool) -> Void
    let updateVisualMarketplace: (Bool) -> Void
    let openHiddenGifts: () -> Void
    let openTargetProfileGifts: () -> Void
    let updateInputText: (String) -> Void
    let addBySlug: () -> Void
    let selectItem: (WardrobeGiftItem) -> Void
    let clearAll: () -> Void

    init(
        selectTargetProfile: @escaping () -> Void,
        copyFromMainProfile: @escaping () -> Void,
        updateEnabled: @escaping (Bool) -> Void,
        updateHideReal: @escaping (Bool) -> Void,
        updateVisualMarketplace: @escaping (Bool) -> Void,
        openHiddenGifts: @escaping () -> Void,
        openTargetProfileGifts: @escaping () -> Void,
        updateInputText: @escaping (String) -> Void,
        addBySlug: @escaping () -> Void,
        selectItem: @escaping (WardrobeGiftItem) -> Void,
        clearAll: @escaping () -> Void
    ) {
        self.selectTargetProfile = selectTargetProfile
        self.copyFromMainProfile = copyFromMainProfile
        self.updateEnabled = updateEnabled
        self.updateHideReal = updateHideReal
        self.updateVisualMarketplace = updateVisualMarketplace
        self.openHiddenGifts = openHiddenGifts
        self.openTargetProfileGifts = openTargetProfileGifts
        self.updateInputText = updateInputText
        self.addBySlug = addBySlug
        self.selectItem = selectItem
        self.clearAll = clearAll
    }
}

private enum GiftWardrobeSection: Int32 {
    case target
    case controls
    case add
    case items
}

private enum GiftWardrobeEntry: ItemListNodeEntry {
    case targetHeader
    case targetProfile(title: String)
    case copyFromMain
    case targetFooter

    case controlsHeader
    case enabled(Bool)
    case hideReal(Bool)
    case visualMarketplace(Bool)
    case hideSelectedGift(hiddenCount: Int, totalCount: Int)
    case openProfile(isSelf: Bool)
    case controlsFooter

    case addHeader
    case slugInput(String)
    case addAction(isLoading: Bool)
    case addFooter

    case itemsHeader
    case emptyPlaceholder
    case giftItem(index: Int, item: WardrobeGiftItem)
    case clearAll
    case itemsFooter

    var section: ItemListSectionId {
        switch self {
        case .targetHeader, .targetProfile, .copyFromMain, .targetFooter:
            return GiftWardrobeSection.target.rawValue
        case .controlsHeader, .enabled, .hideReal, .visualMarketplace, .hideSelectedGift, .openProfile, .controlsFooter:
            return GiftWardrobeSection.controls.rawValue
        case .addHeader, .slugInput, .addAction, .addFooter:
            return GiftWardrobeSection.add.rawValue
        case .itemsHeader, .emptyPlaceholder, .giftItem, .clearAll, .itemsFooter:
            return GiftWardrobeSection.items.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .targetHeader:
            return 0
        case .targetProfile:
            return 1
        case .copyFromMain:
            return 2
        case .targetFooter:
            return 3
        case .controlsHeader:
            return 4
        case .enabled:
            return 5
        case .hideReal:
            return 6
        case .visualMarketplace:
            return 7
        case .hideSelectedGift:
            return 8
        case .openProfile:
            return 9
        case .controlsFooter:
            return 10
        case .addHeader:
            return 11
        case .slugInput:
            return 12
        case .addAction:
            return 13
        case .addFooter:
            return 14
        case .itemsHeader:
            return 15
        case .emptyPlaceholder:
            return 16
        case let .giftItem(index, _):
            return 100 + Int32(index)
        case .clearAll:
            return 10000
        case .itemsFooter:
            return 10001
        }
    }

    static func < (lhs: GiftWardrobeEntry, rhs: GiftWardrobeEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! GiftWardrobeArguments
        switch self {
        case .targetHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ДЛЯ КАКОГО ПРОФИЛЯ", sectionId: self.section)
        case let .targetProfile(title):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Выбранный профиль", label: title, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: {
                arguments.selectTargetProfile()
            })
        case .copyFromMain:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Скопировать сюда мой гардероб", kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.copyFromMainProfile()
            })
        case .targetFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Можно настроить визуальные подарки не только себе, но и любому вашему твинк-аккаунту, другу или каналу (отображается только на этом устройстве)."), sectionId: self.section)
        case .controlsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ВИЗУАЛЬНЫЕ ПОДАРКИ В ПРОФИЛЕ", sectionId: self.section)
        case let .enabled(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Показывать визуальные подарки в профилях", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateEnabled(value)
            })
        case let .hideReal(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Скрыть настоящие подарки", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateHideReal(value)
            })
        case let .visualMarketplace(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Визуальные покупки и дарение в маркете NFT", value: value, sectionId: self.section, style: .blocks, updated: { value in
                arguments.updateVisualMarketplace(value)
            })
        case let .hideSelectedGift(hiddenCount, totalCount):
            let label = hiddenCount > 0 ? "Скрыто: \(hiddenCount)" : "\(totalCount)"
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Скрыть выбранный подарок", label: label, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: {
                arguments.openHiddenGifts()
            })
        case let .openProfile(isSelf):
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: isSelf ? "Открыть мой профиль (Подарки)" : "Открыть выбранный профиль (Подарки)", kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.openTargetProfileGifts()
            })
        case .controlsFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Визуальные подарки в профиле: отображаются только на вашем устройстве."), sectionId: self.section)
        case .addHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ДОБАВИТЬ ПО ССЫЛКЕ ИЛИ @USERNAME", sectionId: self.section)
        case let .slugInput(text):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "Поиск:", textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: text,
                placeholder: "@username или t.me/nft/PlushPepe-1",
                type: .regular(capitalization: false, autocorrection: false),
                returnKeyType: .go,
                spacing: 8.0,
                clearType: .onFocus,
                sectionId: self.section,
                textUpdated: { updatedText in
                    arguments.updateInputText(updatedText)
                },
                action: {
                    arguments.addBySlug()
                }
            )
        case let .addAction(isLoading):
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: isLoading ? "Загрузка подарков..." : "Добавить в гардероб", kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                if !isLoading {
                    arguments.addBySlug()
                }
            })
        case .addFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Можно вставить @username (загрузит подарки из профиля человека/канала), ссылку t.me/nft/PlushPepe-1 или несколько ссылок через пробел. Также можно зажать подарок в любом профиле → «Взять витрину профиля»."), sectionId: self.section)
        case .itemsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "КОМБИНАЦИЯ В ГАРДЕРОБЕ", sectionId: self.section)
        case .emptyPlaceholder:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Гардероб пока пуст. Добавьте подарки по ссылке выше или из любого профиля."), sectionId: self.section)
        case let .giftItem(index, item):
            let title = "\(index + 1). \(item.uniqueGift.title) #\(item.uniqueGift.number)"
            let label = item.isHidden ? "Скрыт" : (item.pinnedToTop ? "Закреплён" : "В сетке")
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: title, label: label, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: {
                arguments.selectItem(item)
            })
        case .clearAll:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Очистить гардероб", kind: .destructive, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.clearAll()
            })
        case .itemsFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Нажмите на подарок, чтобы посмотреть его, поменять порядок в комбинации, закрепить или убрать."), sectionId: self.section)
        }
    }
}

private func giftWardrobeEntries(
    settings: CustomLauncherSettingsState,
    uiState: GiftWardrobeUIState,
    targetTitle: String,
    isTargetSelf: Bool,
    hasMainWardrobe: Bool,
    hiddenCount: Int,
    totalFakeCount: Int,
    items: [WardrobeGiftItem]
) -> [GiftWardrobeEntry] {
    var entries: [GiftWardrobeEntry] = []

    entries.append(.targetHeader)
    entries.append(.targetProfile(title: targetTitle))
    if !isTargetSelf && hasMainWardrobe {
        entries.append(.copyFromMain)
    }
    entries.append(.targetFooter)

    entries.append(.controlsHeader)
    entries.append(.enabled(settings.giftWardrobeEnabled))
    entries.append(.hideReal(settings.giftWardrobeHideRealGifts))
    entries.append(.visualMarketplace(settings.visualMarketplaceEnabled))
    entries.append(.hideSelectedGift(hiddenCount: hiddenCount, totalCount: totalFakeCount))
    entries.append(.openProfile(isSelf: isTargetSelf))
    entries.append(.controlsFooter)

    entries.append(.addHeader)
    entries.append(.slugInput(uiState.inputText))
    entries.append(.addAction(isLoading: uiState.isLoading))
    entries.append(.addFooter)

    entries.append(.itemsHeader)
    if items.isEmpty {
        entries.append(.emptyPlaceholder)
    } else {
        for (index, item) in items.enumerated() {
            entries.append(.giftItem(index: index, item: item))
        }
        entries.append(.clearAll)
    }
    entries.append(.itemsFooter)

    return entries
}

public func giftWardrobeController(context: AccountContext) -> ViewController {
    let uiStateValue = ValuePromise(GiftWardrobeUIState(), ignoreRepeated: true)
    let currentUIState = Atomic<GiftWardrobeUIState>(value: GiftWardrobeUIState())
    let resolveDisposable = MetaDisposable()
    let accountsDisposable = MetaDisposable()

    var presentControllerImpl: ((ViewController) -> Void)?
    var pushControllerImpl: ((ViewController) -> Void)?

    let updateUIState: ((inout GiftWardrobeUIState) -> Void) -> Void = { transform in
        let updated = currentUIState.modify { state in
            var copy = state
            transform(&copy)
            return copy
        }
        uiStateValue.set(updated)
    }

    let arguments = GiftWardrobeArguments(
        selectTargetProfile: {
            accountsDisposable.set((activeAccountsAndPeers(context: context)
            |> take(1)
            |> deliverOnMainQueue).start(next: { _, accountsAndPeers in
                let presentationData = context.sharedContext.currentPresentationData.with { $0 }
                var actions: [TextAlertAction] = [
                    TextAlertAction(type: .defaultAction, title: "Мой текущий профиль", action: {
                        GiftWardrobeStorage.shared.setTarget(nil)
                    })
                ]

                for (_, peer, _) in accountsAndPeers {
                    let peerTitle = peer.debugDisplayTitle
                    actions.append(TextAlertAction(type: .genericAction, title: "Твинк: \(peerTitle)", action: {
                        GiftWardrobeStorage.shared.setTarget(WardrobeTargetPeer(peerId: peer.id, title: peerTitle))
                    }))
                }

                let state = currentUIState.with { $0 }
                if let username = GiftWardrobeStorage.parseUsername(from: state.inputText) {
                    actions.append(TextAlertAction(type: .genericAction, title: "Выбрать @\(username)", action: {
                        updateUIState { $0.isLoading = true }
                        resolveDisposable.set((context.engine.peers.resolvePeerByName(name: username, referrer: nil)
                        |> mapToSignal { result -> Signal<EnginePeer?, NoError> in
                            switch result {
                            case .progress:
                                return .complete()
                            case let .result(peer):
                                return .single(peer)
                            }
                        }
                        |> take(1)
                        |> deliverOnMainQueue).start(next: { peer in
                            updateUIState { $0.isLoading = false }
                            if let peer {
                                GiftWardrobeStorage.shared.setTarget(WardrobeTargetPeer(peerId: peer.id, title: peer.debugDisplayTitle))
                                updateUIState { $0.inputText = "" }
                            } else {
                                presentControllerImpl?(textAlertController(context: context, title: nil, text: "Профиль @\(username) не найден.", actions: [
                                    TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                                ]))
                            }
                        }))
                    }))
                }

                actions.append(TextAlertAction(type: .genericAction, title: presentationData.strings.Common_Cancel, action: {}))

                presentControllerImpl?(textAlertController(
                    context: context,
                    title: "Выбор профиля",
                    text: "Выберите ваш аккаунт (твинк) или сначала введите @username в поле «Поиск» ниже, чтобы назначить гардероб другому человеку/каналу.",
                    actions: actions,
                    actionLayout: .vertical
                ))
            }))
        },
        copyFromMainProfile: {
            let targetPeerId = GiftWardrobeStorage.shared.effectiveTargetPeerId(default: context.account.peerId)
            GiftWardrobeStorage.shared.copyWardrobe(from: context.account.peerId, to: targetPeerId)
            CustomLauncherSettings.shared.update { $0.giftWardrobeEnabled = true }
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            presentControllerImpl?(UndoOverlayController(
                presentationData: presentationData,
                content: .info(title: nil, text: "Гардероб скопирован на выбранный профиль", timeout: 3.0, customUndoText: nil),
                elevatedLayout: false,
                action: { _ in return false }
            ))
        },
        updateEnabled: { value in
            CustomLauncherSettings.shared.update { $0.giftWardrobeEnabled = value }
        },
        updateHideReal: { value in
            CustomLauncherSettings.shared.update { $0.giftWardrobeHideRealGifts = value }
        },
        updateVisualMarketplace: { value in
            CustomLauncherSettings.shared.update { $0.visualMarketplaceEnabled = value }
        },
        openHiddenGifts: {
            pushControllerImpl?(hiddenFakeGiftsController(context: context))
        },
        openTargetProfileGifts: {
            let targetPeerId = GiftWardrobeStorage.shared.effectiveTargetPeerId(default: context.account.peerId)
            let _ = (context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: targetPeerId))
            |> deliverOnMainQueue).start(next: { peer in
                guard let peer else {
                    return
                }
                let mode: PeerInfoControllerMode = targetPeerId == context.account.peerId ? .myProfileGifts : .gifts
                Task { @MainActor in
                    context.sharedContext.pushPeerInfoController(context: context, peer: peer, mode: mode, push: { controller in
                        pushControllerImpl?(controller)
                    })
                }
            })
        },
        updateInputText: { value in
            updateUIState { $0.inputText = value }
        },
        addBySlug: {
            let state = currentUIState.with { $0 }
            if state.isLoading {
                return
            }
            let targetPeerId = GiftWardrobeStorage.shared.effectiveTargetPeerId(default: context.account.peerId)
            let slugs = GiftWardrobeStorage.parseSlugs(from: state.inputText)
            if slugs.isEmpty, let username = GiftWardrobeStorage.parseUsername(from: state.inputText) {
                updateUIState { $0.isLoading = true }
                let signal = context.engine.peers.resolvePeerByName(name: username, referrer: nil)
                |> mapToSignal { result -> Signal<EnginePeer?, NoError> in
                    switch result {
                    case .progress:
                        return .complete()
                    case let .result(peer):
                        return .single(peer)
                    }
                }
                |> take(1)
                |> mapToSignal { peer -> Signal<(EnginePeer?, [(uniqueGift: StarGift.UniqueGift, pinnedToTop: Bool)]), NoError> in
                    guard let peer else {
                        return .single((nil, []))
                    }
                    let profileGifts = ProfileGiftsContext(account: context.account, peerId: peer.id)
                    return profileGifts.state
                    |> filter { state in
                        if case .ready = state.dataState {
                            return true
                        }
                        return false
                    }
                    |> take(1)
                    |> map { state -> (EnginePeer?, [(uniqueGift: StarGift.UniqueGift, pinnedToTop: Bool)]) in
                        let _ = profileGifts
                        let uniqueItems: [(uniqueGift: StarGift.UniqueGift, pinnedToTop: Bool)] = state.gifts.compactMap { entry in
                            if case let .unique(uniqueGift) = entry.gift {
                                return (uniqueGift, entry.pinnedToTop)
                            }
                            return nil
                        }
                        return (peer, uniqueItems)
                    }
                }
                |> deliverOnMainQueue

                resolveDisposable.set(signal.start(next: { peer, uniqueItems in
                    updateUIState { $0.isLoading = false }
                    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
                    guard let peer else {
                        presentControllerImpl?(textAlertController(context: context, title: nil, text: "Пользователь или канал @\(username) не найден.", actions: [
                            TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                        ]))
                        return
                    }
                    guard !uniqueItems.isEmpty else {
                        presentControllerImpl?(textAlertController(context: context, title: nil, text: "У \(peer.debugDisplayTitle) нет открытых уникальных подарков в профиле.", actions: [
                            TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                        ]))
                        return
                    }

                    let applyItems: ([(uniqueGift: StarGift.UniqueGift, pinnedToTop: Bool)]) -> Void = { chosen in
                        GiftWardrobeStorage.shared.addBatch(chosen, for: targetPeerId)
                        CustomLauncherSettings.shared.update { $0.giftWardrobeEnabled = true }
                        updateUIState { $0.inputText = "" }
                        presentControllerImpl?(UndoOverlayController(
                            presentationData: presentationData,
                            content: .info(title: nil, text: "Добавлено подарков из профиля: \(chosen.count)", timeout: 3.0, customUndoText: nil),
                            elevatedLayout: false,
                            action: { _ in return false }
                        ))
                    }

                    let pinnedItems = uniqueItems.filter { $0.pinnedToTop }
                    if !pinnedItems.isEmpty && pinnedItems.count < uniqueItems.count {
                        presentControllerImpl?(textAlertController(
                            context: context,
                            title: peer.debugDisplayTitle,
                            text: "Найдено \(uniqueItems.count) уник. подарков (закреплено: \(pinnedItems.count)). Какие добавить в гардероб?",
                            actions: [
                                TextAlertAction(type: .defaultAction, title: "Только закреплённые (\(pinnedItems.count))", action: {
                                    applyItems(pinnedItems)
                                }),
                                TextAlertAction(type: .genericAction, title: "Все загруженные (\(uniqueItems.count))", action: {
                                    applyItems(uniqueItems)
                                }),
                                TextAlertAction(type: .genericAction, title: presentationData.strings.Common_Cancel, action: {})
                            ],
                            actionLayout: .vertical
                        ))
                    } else {
                        applyItems(uniqueItems)
                    }
                }))
                return
            }

            if slugs.isEmpty {
                let presentationData = context.sharedContext.currentPresentationData.with { $0 }
                presentControllerImpl?(textAlertController(context: context, title: nil, text: "Введите @username или ссылку на подарок, например t.me/nft/PlushPepe-1", actions: [
                    TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                ]))
                return
            }

            updateUIState { $0.isLoading = true }
            let signals = slugs.map { slug -> Signal<StarGift.UniqueGift?, NoError> in
                return context.engine.payments.getUniqueStarGift(slug: slug)
                |> map(Optional.init)
                |> `catch` { _ -> Signal<StarGift.UniqueGift?, NoError> in
                    return .single(nil)
                }
            }

            resolveDisposable.set((combineLatest(signals)
            |> deliverOnMainQueue).start(next: { results in
                var addedCount = 0
                for gift in results.reversed() {
                    if let gift {
                        GiftWardrobeStorage.shared.add(uniqueGift: gift, for: targetPeerId)
                        addedCount += 1
                    }
                }
                if addedCount > 0 {
                    CustomLauncherSettings.shared.update { $0.giftWardrobeEnabled = true }
                }
                updateUIState {
                    $0.isLoading = false
                    if addedCount > 0 {
                        $0.inputText = ""
                    }
                }
                let presentationData = context.sharedContext.currentPresentationData.with { $0 }
                if addedCount > 0 {
                    presentControllerImpl?(UndoOverlayController(
                        presentationData: presentationData,
                        content: .info(title: nil, text: "Добавлено подарков в гардероб: \(addedCount)", timeout: 3.0, customUndoText: nil),
                        elevatedLayout: false,
                        action: { _ in return false }
                    ))
                } else {
                    presentControllerImpl?(textAlertController(context: context, title: nil, text: "Не удалось найти подарок по этой ссылке. Проверьте название и номер, например PlushPepe-1.", actions: [
                        TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                    ]))
                }
            }))
        },
        selectItem: { item in
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let slug = item.slug
            let targetPeerId = GiftWardrobeStorage.shared.effectiveTargetPeerId(default: context.account.peerId)
            let alert = textAlertController(
                context: context,
                title: "\(item.uniqueGift.title) #\(item.uniqueGift.number)",
                text: "Выберите действие для подарка в комбинации:",
                actions: [
                    TextAlertAction(type: .defaultAction, title: "Посмотреть подарок", action: {
                        let giftController = GiftViewScreen(context: context, subject: .uniqueGift(item.uniqueGift, nil))
                        pushControllerImpl?(giftController)
                    }),
                    TextAlertAction(type: .genericAction, title: item.pinnedToTop ? "Открепить" : "Закрепить сверху", action: {
                        GiftWardrobeStorage.shared.togglePinned(slug: slug, for: targetPeerId)
                    }),
                    TextAlertAction(type: .genericAction, title: "В самое начало", action: {
                        GiftWardrobeStorage.shared.moveToTop(slug: slug, for: targetPeerId)
                    }),
                    TextAlertAction(type: .genericAction, title: "Передвинуть выше", action: {
                        GiftWardrobeStorage.shared.moveUp(slug: slug, for: targetPeerId)
                    }),
                    TextAlertAction(type: .genericAction, title: "Передвинуть ниже", action: {
                        GiftWardrobeStorage.shared.moveDown(slug: slug, for: targetPeerId)
                    }),
                    TextAlertAction(type: .destructiveAction, title: "Убрать из гардероба", action: {
                        GiftWardrobeStorage.shared.remove(slug: slug, for: targetPeerId)
                    }),
                    TextAlertAction(type: .genericAction, title: presentationData.strings.Common_Cancel, action: {})
                ],
                actionLayout: .vertical
            )
            presentControllerImpl?(alert)
        },
        clearAll: {
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let targetPeerId = GiftWardrobeStorage.shared.effectiveTargetPeerId(default: context.account.peerId)
            let alert = textAlertController(
                context: context,
                title: "Очистить визуальные подарки?",
                text: "Все визуальные подарки для выбранного профиля будут удалены.",
                actions: [
                    TextAlertAction(type: .genericAction, title: presentationData.strings.Common_Cancel, action: {}),
                    TextAlertAction(type: .destructiveAction, title: "Очистить", action: {
                        GiftWardrobeStorage.shared.clear(for: targetPeerId)
                    })
                ]
            )
            presentControllerImpl?(alert)
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        CustomLauncherSettings.shared.signal,
        uiStateValue.get(),
        GiftWardrobeStorage.shared.signal,
        VisualSentGiftStorage.shared.signal,
        GiftWardrobeStorage.shared.targetSignal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settingsState, uiState, wardrobeMap, _, selectedTarget -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let targetPeerId = selectedTarget?.peerId ?? context.account.peerId
        let isTargetSelf = targetPeerId == context.account.peerId
        let targetTitle = selectedTarget?.title ?? "Мой профиль"
        let wardrobeItems = wardrobeMap[targetPeerId.toInt64()] ?? []
        let hasMainWardrobe = !(wardrobeMap[context.account.peerId.toInt64()]?.isEmpty ?? true)
        let allFake = GiftWardrobeStorage.shared.allFakeGifts(accountPeerId: context.account.peerId)
        let hiddenCount = allFake.filter(\.isHidden).count

        let controllerState = ItemListControllerState(
            presentationData: ItemListPresentationData(presentationData),
            title: .text("Визуальные подарки"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: ItemListPresentationData(presentationData),
            entries: giftWardrobeEntries(
                settings: settingsState,
                uiState: uiState,
                targetTitle: targetTitle,
                isTargetSelf: isTargetSelf,
                hasMainWardrobe: hasMainWardrobe,
                hiddenCount: hiddenCount,
                totalFakeCount: allFake.count,
                items: wardrobeItems
            ),
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    presentControllerImpl = { [weak controller] target in
        controller?.present(target, in: .window(.root))
    }
    pushControllerImpl = { [weak controller] target in
        controller?.push(target)
    }
    return controller
}
