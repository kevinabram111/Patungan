//
//  SplitResult.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// What each person pays. Every amount is whole rupiah, and the shares add up to `total`.
nonisolated struct SplitResult: Hashable, Sendable {
    nonisolated struct Share: Identifiable, Hashable, Sendable {
        var person: String
        var items: [ShareItem]
        /// The person's part of the items, before fees.
        var subtotal: Int
        /// Everything else: service, tax and delivery, minus the discount.
        var fees: Int
        var total: Int

        var id: String { person }
    }

    nonisolated struct ShareItem: Identifiable, Hashable, Sendable {
        var itemID: OrderItem.ID
        var name: String
        var quantity: Int
        /// This person's part of the item; nil when the item has no price yet.
        var amount: Int?
        /// How many people share the item.
        var sharedWith: Int

        var id: OrderItem.ID { itemID }
    }

    var shares: [Share]
    var subtotal: Int
    var discount: Int
    var service: Int
    var tax: Int
    var delivery: Int
    var total: Int

    static let empty = SplitResult(shares: [], subtotal: 0, discount: 0, service: 0, tax: 0, delivery: 0, total: 0)
}
