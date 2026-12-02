//
//  BillMerger.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Combines a fresh reading with the bill on screen, so a re-read never undoes the user's own edits.
nonisolated enum BillMerger {
    /// Rules:
    /// - An item the user edited replaces the new item it matches (same line, same item name).
    /// - An edited item whose line still exists, but no longer matches anything, is kept.
    /// - An edited item whose line is gone is dropped, because the user removed the order.
    /// - Items that look the same as before keep their old IDs, so the selection survives the re-read.
    static func merge(new: Bill, old: Bill) -> Bill {
        var merged = new
        var used = Set<OrderItem.ID>()

        for index in merged.items.indices {
            let item = merged.items[index]
            if let previous = old.items.first(where: { !used.contains($0.id) && matches($0, item) && !$0.editedByUser
                && $0.owners == item.owners }) {
                merged.items[index] = OrderItem(id: previous.id, name: item.name, owners: item.owners,
                                                quantity: item.quantity, lineTotal: item.lineTotal,
                                                sourceLine: item.sourceLine)
                used.insert(previous.id)
            }
        }

        for edited in old.items where edited.editedByUser {
            if let index = merged.items.firstIndex(where: { !used.contains($0.id) && matches(edited, $0) && !$0.editedByUser }) {
                merged.items[index] = edited
                used.insert(edited.id)
            } else if edited.sourceLine == nil || merged.lineStatuses[edited.sourceLine ?? 0] != nil {
                merged.items.append(edited)
            }
        }

        for owner in merged.items.flatMap(\.owners) where !merged.people.contains(owner) {
            merged.people.append(owner)
        }
        return merged
    }

    private static func matches(_ a: OrderItem, _ b: OrderItem) -> Bool {
        a.sourceLine == b.sourceLine && OrderResolver.sameItem(a.name, b.name)
    }
}
