import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext

private final class HiddenFakeGiftsArguments {
    let toggleHidden: (String, Bool) -> Void
    let showAllHidden: () -> Void

    init(
        toggleHidden: @escaping (String, Bool) -> Void,
        showAllHidden: @escaping () -> Void
    ) {
        self.toggleHidden = toggleHidden
        self.showAllHidden = showAllHidden
    }
}

private enum HiddenFakeGiftsSection: Int32 {
    case actions
    case items
}

private enum HiddenFakeGiftsEntry: ItemListNodeEntry {
    case showAll(hiddenCount: Int)
    case itemsHeader
    case emptyPlaceholder
    case giftItem(index: Int, entry: GhostFakeGiftEntry, ownerTitle: String)
    case itemsFooter

    var section: ItemListSectionId {
        switch self {
        case .showAll:
            return HiddenFakeGiftsSection.actions.rawValue
        case .itemsHeader, .emptyPlaceholder, .giftItem, .itemsFooter:
            return HiddenFakeGiftsSection.items.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .showAll:
            return 0
        case .itemsHeader:
            return 1
        case .emptyPlaceholder:
            return 2
        case let .giftItem(index, _, _):
            return 100 + Int32(index)
        case .itemsFooter:
            return 10000
        }
    }

    static func < (lhs: HiddenFakeGiftsEntry, rhs: HiddenFakeGiftsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! HiddenFakeGiftsArguments
        switch self {
        case let .showAll(hiddenCount):
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: "Показать все скрытые (\(hiddenCount))",
                kind: .generic,
                alignment: .natural,
                sectionId: self.section,
                style: .blocks,
                action: {
                    arguments.showAllHidden()
                }
            )
        case .itemsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ЛОКАЛЬНЫЕ ПОДАРКИ", sectionId: self.section)
        case .emptyPlaceholder:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Пока нет добавленных визуальных подарков."), sectionId: self.section)
        case let .giftItem(_, entry, ownerTitle):
            let numberPart = entry.number.map { " #\($0)" } ?? ""
            let statusPart = entry.isHidden ? "Скрыт" : "Виден"
            let titleText = "\(entry.title)\(numberPart) • \(ownerTitle) (\(statusPart))"
            let giftId = entry.id
            let isHidden = entry.isHidden
            return ItemListSwitchItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: titleText,
                value: isHidden,
                sectionId: self.section,
                style: .blocks,
                updated: { newValue in
                    arguments.toggleHidden(giftId, newValue)
                }
            )
        case .itemsFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Переключатель «Скрыт» мгновенно убирает подарок из профиля и общих счётчиков без удаления из базы."), sectionId: self.section)
        }
    }
}

public func hiddenFakeGiftsController(context: AccountContext) -> ViewController {
    let arguments = HiddenFakeGiftsArguments(
        toggleHidden: { id, isHidden in
            GiftWardrobeStorage.shared.setFakeGiftHidden(id: id, isHidden: isHidden)
        },
        showAllHidden: {
            GiftWardrobeStorage.shared.showAllHiddenFakeGifts(accountPeerId: context.account.peerId)
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        GiftWardrobeStorage.shared.signal,
        VisualSentGiftStorage.shared.signal
    )
    |> mapToSignal { presentationData, _, _ -> Signal<(PresentationData, [GhostFakeGiftEntry], [EnginePeer.Id: EnginePeer]), NoError> in
        let entries = GiftWardrobeStorage.shared.allFakeGifts(accountPeerId: context.account.peerId)
        let targetPeerIds = Set(entries.map { EnginePeer.Id($0.targetPeerId) })
        if targetPeerIds.isEmpty {
            return .single((presentationData, entries, [:]))
        }
        return context.engine.data.get(EngineDataMap(targetPeerIds.map(TelegramEngine.EngineData.Item.Peer.Peer.init(id:))))
        |> map { peerMap -> (PresentationData, [GhostFakeGiftEntry], [EnginePeer.Id: EnginePeer]) in
            var resolved: [EnginePeer.Id: EnginePeer] = [:]
            for (id, maybePeer) in peerMap {
                if let peer = maybePeer {
                    resolved[id] = peer
                }
            }
            return (presentationData, entries, resolved)
        }
    }
    |> deliverOnMainQueue
    |> map { presentationData, allEntries, peerMap -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var entries: [HiddenFakeGiftsEntry] = []
        let hiddenCount = allEntries.filter(\.isHidden).count
        if hiddenCount > 0 {
            entries.append(.showAll(hiddenCount: hiddenCount))
        }
        entries.append(.itemsHeader)
        if allEntries.isEmpty {
            entries.append(.emptyPlaceholder)
        } else {
            for (index, item) in allEntries.enumerated() {
                let ownerTitle: String
                if item.targetPeerId == context.account.peerId.toInt64() {
                    ownerTitle = "Мой профиль"
                } else if let peer = peerMap[EnginePeer.Id(item.targetPeerId)] {
                    ownerTitle = peer.compactDisplayTitle
                } else {
                    ownerTitle = "ID \(item.targetPeerId)"
                }
                entries.append(.giftItem(index: index, entry: item, ownerTitle: ownerTitle))
            }
        }
        entries.append(.itemsFooter)

        let controllerState = ItemListControllerState(
            presentationData: ItemListPresentationData(presentationData),
            title: .text("Скрытие подарков"),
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
