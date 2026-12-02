//
//  SplitCalculatorTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

@Suite("SplitCalculator")
struct SplitCalculatorTests {
    func item(_ name: String, _ total: Int?, _ owners: [String]) -> OrderItem {
        OrderItem(name: name, owners: owners, lineTotal: total, sourceLine: 1)
    }

    @Test func theWorkedExample() {
        var fees = FeeSettings()
        fees.servicePercent = 5
        fees.taxPercent = 10
        let bill = Bill(people: ["Andi", "Budi", "Caca"], items: [
            item("nasi goreng", 25_000, ["Andi"]),
            item("es teh", 16_000, ["Budi"]),
            item("mie ayam", 22_000, ["Caca"]),
            item("pizza", 90_000, ["Andi", "Budi", "Caca"]),
        ], fees: fees, lineStatuses: [:], statedTotal: nil)

        let split = SplitCalculator.split(bill)

        #expect(split.shares.map(\.total) == [63_525, 53_130, 60_060])
        #expect(split.total == 176_715)
        #expect(split.subtotal == 153_000)
    }

    @Test func sharesAlwaysAddUpToTheTotal() {
        var fees = FeeSettings()
        fees.servicePercent = 7
        fees.taxPercent = 11
        fees.delivery = 10_000
        let bill = Bill(people: ["A", "B", "C"], items: [item("kopi", 10_000, ["A", "B", "C"])],
                        fees: fees, lineStatuses: [:], statedTotal: nil)

        let split = SplitCalculator.split(bill)

        #expect(split.shares.map(\.total).reduce(0, +) == split.total)
    }

    @Test func aPercentDiscountIsSharedByWhatEachOrdered() {
        var fees = FeeSettings()
        fees.discountKind = .percent
        fees.discountValue = 10
        let bill = Bill(people: ["A", "B"], items: [item("x", 30_000, ["A"]), item("y", 10_000, ["B"])],
                        fees: fees, lineStatuses: [:], statedTotal: nil)

        #expect(SplitCalculator.split(bill).shares.map(\.total) == [27_000, 9_000])
    }

    @Test func taxCanSkipTheServiceCharge() {
        var fees = FeeSettings()
        fees.servicePercent = 10
        fees.taxPercent = 10
        fees.taxOnService = false
        let bill = Bill(people: ["A"], items: [item("x", 100_000, ["A"])], fees: fees, lineStatuses: [:], statedTotal: nil)

        #expect(SplitCalculator.split(bill).total == 120_000)
    }

    @Test func anUnpricedItemCountsAsZeroUntilItHasAPrice() {
        let bill = Bill(people: ["A"], items: [item("x", nil, ["A"]), item("y", 5_000, ["A"])],
                        fees: .none, lineStatuses: [:], statedTotal: nil)

        let split = SplitCalculator.split(bill)

        #expect(split.total == 5_000)
        #expect(split.shares[0].items.first?.amount == nil)
    }

    @Test func largestRemainderKeepsTheSum() {
        #expect(SplitCalculator.largestRemainder([3_333.33, 3_333.33, 3_333.34]) == [3_333, 3_333, 3_334])
        #expect(SplitCalculator.largestRemainder([0.5, 0.5]).reduce(0, +) == 1)
    }
}
