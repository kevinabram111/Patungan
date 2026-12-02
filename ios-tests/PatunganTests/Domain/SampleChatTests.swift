//
//  SampleChatTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

/// The whole pipeline on the 15 sample chats: preprocess, the recorded Sahabat-AI readings, resolve, fees and split.
@Suite("Sample chats")
struct SampleChatTests {
    @Test(arguments: SampleChats.all.map(\.id))
    func comesToTheExpectedTotals(id: String) throws {
        let sample = try #require(SampleChats.all.first { $0.id == id })
        let expected = try #require(SampleExpectations.byID[id])
        let lines = ChatPreprocessor.lines(from: sample.text)
        let reading = ChatReading(lines: lines.map { RecordedReadings.reading(for: $0) ?? .empty(line: $0.number) })

        var bill = OrderResolver.resolve(lines, reading)
        for index in bill.items.indices where bill.items[index].lineTotal == nil {
            bill.items[index].lineTotal = expected.enteredPrices[bill.items[index].name.lowercased()]
        }
        let split = SplitCalculator.split(bill)

        let totals = Dictionary(uniqueKeysWithValues: split.shares.map { ($0.person.lowercased(), $0.total) })
        let wanted = Dictionary(uniqueKeysWithValues: expected.totals.map { ($0.key.lowercased(), $0.value) })
        #expect(totals == wanted)
        #expect(split.shares.map(\.total).reduce(0, +) == split.total)
    }

    @Test(arguments: SampleChats.all.map(\.id))
    func findsTheFeesInTheChat(id: String) throws {
        let sample = try #require(SampleChats.all.first { $0.id == id })
        let expected = try #require(SampleExpectations.byID[id])
        let fees = FeeParser.parse(ChatPreprocessor.lines(from: sample.text)).fees

        #expect(fees.servicePercent == expected.servicePercent)
        #expect(fees.taxPercent == expected.taxPercent)
        #expect(fees.delivery == expected.delivery)
        #expect(Int(fees.discountKind == .amount ? fees.discountValue : 0) == expected.discount)
    }

    @Test func everySampleLineHasARecordedReading() {
        for sample in SampleChats.all {
            for line in ChatPreprocessor.lines(from: sample.text) {
                #expect(RecordedReadings.reading(for: line) != nil, "\(sample.id) line \(line.number)")
            }
        }
    }
}
