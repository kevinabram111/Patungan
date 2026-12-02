//
//  ParserTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

@Suite("RupiahParser")
struct RupiahParserTests {
    @Test(arguments: [
        ("25rb", 25_000), ("25 rb", 25_000), ("25ribu", 25_000), ("25k", 25_000), ("25K", 25_000),
        ("25.000", 25_000), ("Rp25.000", 25_000), ("Rp 25.000,-", 25_000), ("1,5jt", 1_500_000),
        ("1.5jt", 1_500_000), ("goceng", 5_000), ("ceban", 10_000), ("@7rb", 7_000),
    ])
    func readsCommonFormats(text: String, value: Int) {
        #expect(RupiahParser.parse(text) == value)
    }

    @Test func aBareSmallNumberIsUnclear() {
        #expect(RupiahParser.parse("25") == nil)
        #expect(RupiahParser.parse("") == nil)
    }
}

@Suite("ChatPreprocessor")
struct ChatPreprocessorTests {
    @Test func dropsTimestampsAndSplitsTheSender() {
        let lines = ChatPreprocessor.lines(from: "[21/11/26 12.02] Budi: aku ayam geprek 18rb\n\nService 5%")
        #expect(lines == [
            ChatLine(number: 1, sender: "Budi", text: "aku ayam geprek 18rb"),
            ChatLine(number: 2, sender: nil, text: "Service 5%"),
        ])
    }
}

@Suite("FeeParser")
struct FeeParserTests {
    @Test func findsAPercentDiscountAndAStatedTotal() {
        let lines = ChatPreprocessor.lines(from: "A: kopi 20rb\npromo 20%\ntotal 16rb")
        let result = FeeParser.parse(lines)
        #expect(result.fees.discountKind == .percent)
        #expect(result.fees.discountValue == 20)
        #expect(result.statedTotal == 16_000)
        #expect(result.feeLines == [2, 3])
    }
}

@Suite("RupiahFormatter")
struct RupiahFormatterTests {
    @Test func groupsThousandsWithDots() {
        #expect(RupiahFormatter.string(63_525) == "Rp63.525")
        #expect(RupiahFormatter.string(500) == "Rp500")
        #expect(RupiahFormatter.string(1_500_000) == "Rp1.500.000")
        #expect(RupiahFormatter.string(-15_000) == "−Rp15.000")
    }
}

@Suite("Resolver quantity and shared prices")
struct ResolverQuantityTests {
    @Test func aSpiceLevelIsNotAQuantity() {
        #expect(OrderResolver.quantityEvidence("ayam geprek level 3 20rb").isEmpty)
        #expect(OrderResolver.quantityEvidence("mie pedas level 2 12rb 2x") == [2])
    }

    @Test func aSharedItemsPriceWithoutAtIsForAllUnits() {
        let lines = ChatPreprocessor.lines(from: "Budi: aku bakso 20rb\nSasa: es jeruk 3 buat kita bertiga 21rb\nTono: aku sate 30rb")
        let bill = OrderResolver.resolve(lines, ChatReading(lines: lines.map(RuleBasedChatReader.readLine)))
        let esJeruk = bill.items.first { $0.name.lowercased().contains("es jeruk") }

        #expect(esJeruk?.lineTotal == 21_000)
        #expect(esJeruk?.owners.count == 3)
    }
}

@Suite("Cancellations")
struct CancellationTests {
    func resolve(_ chat: String) -> Bill {
        let lines = ChatPreprocessor.lines(from: chat)
        return OrderResolver.resolve(lines, ChatReading(lines: lines.map(RuleBasedChatReader.readLine)))
    }

    @Test(arguments: [
        ("eh ga jdi kerupuk deh, wkwk", "kerupuk deh"), ("eh ga jadi sate, ganti soto 25rb", "sate"),
        ("gk jd sate ganti bakso", "sate"), ("aku ga usah nasi", "nasi"), ("gajadi kerupuk", "kerupuk"),
        ("batalin es teh ya", "es teh ya"), ("ga jadi deh", "deh"), ("tidak jadi", ""),
    ])
    func findsCancellationsInShorthand(text: String, target: String) {
        #expect(OrderResolver.cancellation(in: text)?.target == target)
    }

    @Test(arguments: ["aku jadi pesen bakso", "ga pake sambel", "mami tambah kerupuk goceng deh", "bang jadi beli"])
    func ignoresLinesThatDontCancel(text: String) {
        #expect(OrderResolver.cancellation(in: text) == nil)
    }

    @Test func shorthandCancelsTheSendersItem() {
        let bill = resolve("Mami: nasgor seafood 32rb\nMami: tambah kerupuk goceng deh\nMami: eh ga jdi kerupuk deh, wkwk")

        #expect(!bill.items.contains { $0.name.lowercased().contains("kerupuk") })
        #expect(bill.lineStatuses[3] == .parsed)
    }

    @Test func aCancellationTheReaderMissedIsStillApplied() {
        let lines = ChatPreprocessor.lines(from: "Mami: kerupuk 5rb\nMami: eh ga jdi kerupuk deh")
        let reading = ChatReading(lines: [
            LineReading(line: 1, items: [ItemReading(name: "kerupuk", quantity: 1, priceText: "5rb", priceIsForAllUnits: false,
                                                     forNames: [])], cancels: [], sameAs: nil),
            .empty(line: 2),
        ])
        let bill = OrderResolver.resolve(lines, reading)

        #expect(bill.items.isEmpty)
    }

    @Test func onlyTheSendersOwnItemIsCancelled() {
        let bill = resolve("Budi: kerupuk 5rb\nSasa: aku bakso 20rb\nSasa: ga jadi kerupuk")

        #expect(bill.items.contains { $0.name.lowercased().contains("kerupuk") && $0.owners == ["Budi"] })
        #expect(bill.lineStatuses[3] == .unclear("Looks like a cancellation"))
    }

    @Test func aCancellationThatMatchesNothingIsFlagged() {
        let lines = ChatPreprocessor.lines(from: "Budi: aku bakso 20rb\nBudi: ga jadi deh")
        let bill = OrderResolver.resolve(lines, ChatReading(lines: lines.map(RuleBasedChatReader.readLine)))
        let issues = BillChecker.issues(in: bill, split: SplitCalculator.split(bill), lines: lines)

        #expect(bill.items.count == 1)
        #expect(issues.map(\.title) == ["Looks like a cancellation"])
    }

    @Test func oneCancellationRemovesOneItem() {
        let bill = resolve("Budi: kerupuk 5rb\nBudi: kerupuk 5rb lagi\nBudi: ga jadi kerupuk")

        #expect(bill.items.filter { $0.name.lowercased().contains("kerupuk") }.count == 1)
    }
}

