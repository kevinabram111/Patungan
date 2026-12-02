//
//  SplitCalculator.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Works out each person's share. A pure function of the bill, so the split can never drift from it.
///
/// The rules:
/// - A shared item is divided equally between its owners.
/// - The discount is shared in proportion to each person's subtotal.
/// - Service is charged on the discounted subtotal.
/// - Tax is charged on the discounted subtotal plus service, or without service when `taxOnService` is off.
/// - Delivery is split equally between everyone on the bill.
/// - Amounts are computed exactly, then each person is rounded to Rp1 by largest remainder, so the shares add up to the total.
nonisolated enum SplitCalculator {
    static func split(_ bill: Bill) -> SplitResult {
        var people = bill.people
        for owner in bill.items.flatMap(\.owners) where !people.contains(owner) {
            people.append(owner)
        }
        guard !people.isEmpty else { return .empty }

        var subtotals = [String: Double]()
        var shareItems = [String: [SplitResult.ShareItem]]()
        for item in bill.items where !item.owners.isEmpty {
            let each = item.lineTotal.map { Double($0) / Double(item.owners.count) }
            for owner in item.owners {
                subtotals[owner, default: 0] += each ?? 0
                shareItems[owner, default: []].append(SplitResult.ShareItem(
                    itemID: item.id, name: item.name, quantity: item.quantity,
                    amount: each.map { Int($0.rounded()) }, sharedWith: item.owners.count))
            }
        }

        let fees = bill.fees
        let subtotal = people.reduce(0) { $0 + (subtotals[$1] ?? 0) }
        let discount: Double
        switch fees.discountKind {
        case .off: discount = 0
        case .amount: discount = min(max(fees.discountValue, 0), subtotal)
        case .percent: discount = subtotal * min(max(fees.discountValue, 0), 100) / 100
        }
        let deliveryEach = Double(max(fees.delivery, 0)) / Double(people.count)

        var exactTotals: [Double] = []
        var serviceSum = 0.0, taxSum = 0.0
        for person in people {
            let own = subtotals[person] ?? 0
            let base = own - (subtotal > 0 ? discount * own / subtotal : 0)
            let service = base * fees.servicePercent / 100
            let tax = (base + (fees.taxOnService ? service : 0)) * fees.taxPercent / 100
            serviceSum += service
            taxSum += tax
            exactTotals.append(base + service + tax + deliveryEach)
        }
        let totals = largestRemainder(exactTotals)

        let shares = people.enumerated().map { index, person in
            let own = Int((subtotals[person] ?? 0).rounded())
            return SplitResult.Share(person: person, items: shareItems[person] ?? [], subtotal: own,
                                     fees: totals[index] - own, total: totals[index])
        }
        return SplitResult(shares: shares, subtotal: Int(subtotal.rounded()), discount: Int(discount.rounded()),
                           service: Int(serviceSum.rounded()), tax: Int(taxSum.rounded()),
                           delivery: max(fees.delivery, 0), total: totals.reduce(0, +))
    }

    /// Rounds each amount to a whole rupiah so the results add up to the rounded sum of the exact amounts.
    static func largestRemainder(_ amounts: [Double]) -> [Int] {
        let target = Int(amounts.reduce(0, +).rounded())
        var rounded = amounts.map { Int($0.rounded(.down)) }
        var left = target - rounded.reduce(0, +)
        let byRemainder = amounts.indices.sorted {
            (amounts[$0] - amounts[$0].rounded(.down)) > (amounts[$1] - amounts[$1].rounded(.down))
        }
        var position = 0
        while left > 0 && !byRemainder.isEmpty {
            rounded[byRemainder[position % byRemainder.count]] += 1
            left -= 1
            position += 1
        }
        return rounded
    }
}
