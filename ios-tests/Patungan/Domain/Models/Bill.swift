//
//  Bill.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// The bill the split is computed from: people, items, fees and how each chat line was read.
nonisolated struct Bill: Hashable, Sendable {
    var people: [String]
    var items: [OrderItem]
    var fees: FeeSettings
    /// How each chat line was read, by line number.
    var lineStatuses: [Int: LineStatus]
    /// A total written in the chat ("total 176rb"), compared against the computed total.
    var statedTotal: Int?

    static let empty = Bill(people: [], items: [], fees: .none, lineStatuses: [:], statedTotal: nil)

    var isEmpty: Bool { items.isEmpty }

    func items(fromLine line: Int) -> [OrderItem] {
        items.filter { $0.sourceLine == line }
    }

    /// Items with no owners yet, such as receipt items no order claimed.
    var unclaimedItems: [OrderItem] {
        items.filter(\.owners.isEmpty)
    }
}

/// How one chat line was read; the chat pane marks each line with it.
nonisolated enum LineStatus: Hashable, Sendable {
    /// The line ordered, cancelled or copied something.
    case parsed
    /// The line sets a fee: service, tax, delivery, discount or a total.
    case fee
    /// A priced line without a sender, such as a pasted receipt or menu.
    case menu
    /// Chit-chat, questions and other lines with nothing to split.
    case ignored
    /// Something on the line needs the user's eye; the text says what.
    case unclear(String)
    /// The user changed this line's items in the split, so the split, not the line's text, is what counts.
    case edited
}

/// An item the user deleted in the split, remembered by its chat line (sender and text) and its name.
/// A re-read would otherwise bring it back; once the line's text changes, the line is read fresh and the item can return.
nonisolated struct DeletedItem: Hashable, Sendable {
    /// The line as "sender|text", the same key the reading cache uses.
    var lineKey: String
    var name: String

    static func lineKey(for line: ChatLine) -> String {
        "\(line.sender ?? "")|\(line.text)"
    }
}

extension Bill {
    /// Takes out items the user deleted in the split, after a re-read put them back.
    /// A line left with no items shows as changed in the split.
    mutating func removeDeletedItems(_ deleted: Set<DeletedItem>, lines: [ChatLine]) {
        guard !deleted.isEmpty else { return }
        let keys = Dictionary(lines.map { ($0.number, DeletedItem.lineKey(for: $0)) }, uniquingKeysWith: { first, _ in first })
        var touchedLines = Set<Int>()
        items.removeAll { item in
            guard !item.editedByUser, let line = item.sourceLine, let key = keys[line] else { return false }
            let isDeleted = deleted.contains { $0.lineKey == key && OrderResolver.sameItem($0.name, item.name) }
            if isDeleted { touchedLines.insert(line) }
            return isDeleted
        }
        for line in touchedLines where items(fromLine: line).isEmpty {
            lineStatuses[line] = .edited
        }
    }

    /// Moves items and line marks to their lines' new numbers after lines were added, deleted or moved.
    /// Lines are matched by sender and text, in order; an item whose line is gone or was retyped is dropped, so the fresh reading of the line counts.
    mutating func remapLines(from old: [ChatLine], to new: [ChatLine]) {
        guard !old.isEmpty, old != new else { return }
        var available: [String: [Int]] = [:]
        for line in new {
            available[DeletedItem.lineKey(for: line), default: []].append(line.number)
        }
        var mapping: [Int: Int] = [:]
        for line in old {
            let key = DeletedItem.lineKey(for: line)
            if var numbers = available[key], !numbers.isEmpty {
                mapping[line.number] = numbers.removeFirst()
                available[key] = numbers
            }
        }
        items = items.compactMap { item in
            guard let line = item.sourceLine else { return item }
            guard let moved = mapping[line] else { return nil }
            var item = item
            item.sourceLine = moved
            return item
        }
        var statuses: [Int: LineStatus] = [:]
        for (line, status) in lineStatuses {
            if let moved = mapping[line] {
                statuses[moved] = status
            }
        }
        lineStatuses = statuses
    }

    /// Brings line statuses in step with items the user changed in the split, so the chat side always shows the same as the split.
    /// A line whose items were edited shows as changed, or still names the item that has no price.
    mutating func reconcileEditedLines() {
        let editedLines = Set(items.filter(\.editedByUser).compactMap(\.sourceLine))
        for line in editedLines {
            if let unpriced = items(fromLine: line).first(where: { $0.lineTotal == nil && !$0.owners.isEmpty }) {
                lineStatuses[line] = .unclear("No price for \(unpriced.name)")
            } else {
                lineStatuses[line] = .edited
            }
        }
    }
}

/// One entry in the Needs a look banner.
nonisolated struct BillIssue: Identifiable, Hashable, Sendable {
    nonisolated enum Kind: Hashable, Sendable {
        case unpricedItem(OrderItem.ID)
        case unclearLine(Int)
        case totalMismatch(stated: Int, computed: Int)
        /// Receipt items nobody has claimed yet, grouped into one entry.
        case unclaimedItems(count: Int)
    }

    var kind: Kind
    var title: String
    var detail: String

    var id: String {
        switch kind {
        case .unpricedItem(let id): return "item-\(id.uuidString)"
        case .unclearLine(let line): return "line-\(line)"
        case .totalMismatch: return "total"
        case .unclaimedItems: return "unclaimed"
        }
    }
}
