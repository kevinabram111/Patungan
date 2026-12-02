//
//  BillMergerTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

@Suite("BillMerger")
struct BillMergerTests {
    func bill(_ items: [OrderItem], lines: [Int] = [1, 2]) -> Bill {
        Bill(people: ["A", "B"], items: items, fees: .none,
             lineStatuses: Dictionary(uniqueKeysWithValues: lines.map { ($0, LineStatus.parsed) }), statedTotal: nil)
    }

    @Test func aUserEditSurvivesARead() {
        var edited = OrderItem(name: "bakso", owners: ["A"], lineTotal: 25_000, sourceLine: 1)
        edited.editedByUser = true
        let fresh = bill([OrderItem(name: "bakso", owners: ["A"], lineTotal: 20_000, sourceLine: 1)])

        let merged = BillMerger.merge(new: fresh, old: bill([edited]))

        #expect(merged.items.count == 1)
        #expect(merged.items[0].lineTotal == 25_000)
        #expect(merged.items[0].id == edited.id)
    }

    @Test func unchangedItemsKeepTheirIDs() {
        let old = OrderItem(name: "kopi", owners: ["B"], lineTotal: 18_000, sourceLine: 2)
        let merged = BillMerger.merge(new: bill([OrderItem(name: "kopi", owners: ["B"], lineTotal: 18_000, sourceLine: 2)]),
                                      old: bill([old]))
        #expect(merged.items[0].id == old.id)
    }

    @Test func anEditOnADeletedLineIsDropped() {
        var edited = OrderItem(name: "sate", owners: ["A"], lineTotal: 30_000, sourceLine: 2)
        edited.editedByUser = true
        let merged = BillMerger.merge(new: bill([], lines: [1]), old: bill([edited]))
        #expect(merged.items.isEmpty)
    }
}
