//
//  OrderItem.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// One item on the bill, with the people who share it.
nonisolated struct OrderItem: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    /// The people who share this item equally.
    var owners: [String]
    var quantity: Int
    /// The price for all units together; nil when the chat gives no price.
    var lineTotal: Int?
    /// The chat line the item came from; nil for an item the user added.
    var sourceLine: Int?
    /// True once the user changed the item, so a re-read keeps their version.
    var editedByUser: Bool

    init(id: UUID = UUID(), name: String, owners: [String], quantity: Int = 1, lineTotal: Int?,
         sourceLine: Int?, editedByUser: Bool = false) {
        self.id = id
        self.name = name
        self.owners = owners
        self.quantity = max(1, quantity)
        self.lineTotal = lineTotal
        self.sourceLine = sourceLine
        self.editedByUser = editedByUser
    }

    /// The price of one unit, rounded down to the rupiah.
    var unitPrice: Int? {
        lineTotal.map { $0 / quantity }
    }
}
