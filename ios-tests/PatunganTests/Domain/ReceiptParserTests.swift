//
//  ReceiptParserTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

@Suite("ReceiptParser")
struct ReceiptParserTests {
    /// A warung receipt as Vision's rows: header, items, fees, then payment noise.
    static let warungRows = [
        "WARUNG BU TINI", "Jl. Kemang Raya No. 12", "12/11/2026 19:42",
        "Nasi Goreng 25.000", "Mie Goreng 23.000", "Es Jeruk 3 x 8.000 24.000",
        "Subtotal 72.000", "Service 5% 3.600", "PB1 10% 7.560", "Total 83.160",
        "Tunai 100.000", "Kembali 16.840", "Terima kasih",
    ]

    @Test func readsItemsFeesAndTotalAndSkipsTheNoise() {
        let receipt = ReceiptParser.parse(Self.warungRows)

        #expect(receipt.items == [
            .init(name: "Nasi Goreng", quantity: 1, unitPrice: 25_000),
            .init(name: "Mie Goreng", quantity: 1, unitPrice: 23_000),
            .init(name: "Es Jeruk", quantity: 3, unitPrice: 8_000),
        ])
        #expect(receipt.subtotal == 72_000)
        #expect(receipt.servicePercent == 5)
        #expect(receipt.taxPercent == 10)
        #expect(receipt.total == 83_160)
    }

    @Test func turnsFeeAmountsIntoPercentagesAndJoinsTwoLineItems() {
        let receipt = ReceiptParser.parse([
            "NASI GORENG SPESIAL", "2 x 28.000 56.000", "Teh Tawar @ 5.000", "Kerupuk 2x3.000",
            "Sub Total 67.000", "Diskon (7.000)", "Service 3.000", "PPN 6.300", "Grand Total 69.300",
        ])

        #expect(receipt.items == [
            .init(name: "Nasi goreng spesial", quantity: 2, unitPrice: 28_000),
            .init(name: "Teh Tawar", quantity: 1, unitPrice: 5_000),
            .init(name: "Kerupuk", quantity: 2, unitPrice: 3_000),
        ])
        #expect(receipt.discount == 7_000)
        #expect(receipt.servicePercent == 5)
        #expect(receipt.taxPercent == 10)
        #expect(receipt.total == 69_300)
    }

    @Test func readsADeliveryOrderWithTheQuantityFirst() {
        let receipt = ReceiptParser.parse([
            "2x Nasi Goreng Rp50.000", "1x Es Teh Manis Rp8.000", "Subtotal Rp58.000",
            "Ongkir Rp12.000", "Biaya layanan Rp2.000", "Total Rp72.000",
        ])

        #expect(receipt.items == [
            .init(name: "Nasi Goreng", quantity: 2, unitPrice: 25_000),
            .init(name: "Es Teh Manis", quantity: 1, unitPrice: 8_000),
        ])
        #expect(receipt.delivery == 14_000)
        #expect(receipt.total == 72_000)
    }

    @Test(arguments: [("25.000", 25_000), ("25,000", 25_000), ("25.000,00", 25_000), ("25000", 25_000),
                      ("1.250.000", 1_250_000)])
    func readsMoney(token: String, value: Int) {
        #expect(ReceiptParser.amount(token) == value)
    }

    @Test(arguments: ["12", "350ml", "2x", "10%"])
    func ignoresWhatIsNotMoney(token: String) {
        #expect(ReceiptParser.amount(token) == nil)
    }

    @Test func groupsTextIntoRowsTopToBottomAndLeftToRight() {
        let texts = [
            RecognizedText(text: "25.000", minX: 0.7, midY: 0.801, width: 0.2, height: 0.02),
            RecognizedText(text: "Nasi Goreng", minX: 0.1, midY: 0.8, width: 0.3, height: 0.02),
            RecognizedText(text: "Es Jeruk", minX: 0.1, midY: 0.76, width: 0.25, height: 0.02),
            RecognizedText(text: "8.000", minX: 0.7, midY: 0.758, width: 0.15, height: 0.02),
        ]
        let rows = TextRow.rows(from: texts)

        #expect(rows.map(\.text) == ["Nasi Goreng 25.000", "Es Jeruk 8.000"])
        #expect(rows.first?.minX == 0.1)
        #expect(rows.first.map { abs($0.maxX - 0.9) < 0.0001 } == true)
    }

    @Test func writesChatLinesTheResolverAlreadyReads() {
        let lines = ReceiptParser.chatLines(for: ReceiptParser.parse(Self.warungRows))

        #expect(lines == [
            "Struk", "Nasi Goreng 25.000", "Mie Goreng 23.000", "Es Jeruk 3x @8.000",
            "Subtotal 72.000", "Service 5%", "PB1 10%", "Total 83.160",
        ])
    }

    @Test func aSecondScanReplacesTheFirstBlock() {
        let first = ReceiptParser.parse(["Kopi Susu 25.000"])
        let second = ReceiptParser.parse(["Es Teh 5.000"])
        var chat = ReceiptParser.insert(first, into: "Rani: aku kopi susu")
        chat = ReceiptParser.insert(second, into: chat)

        #expect(chat == "Struk\nEs Teh 5.000\n\nRani: aku kopi susu")
    }
}

@Suite("Receipt and chat together")
struct ReceiptAndChatTests {
    func resolve(_ chat: String) -> Bill {
        let lines = ChatPreprocessor.lines(from: chat)
        return OrderResolver.resolve(lines, ChatReading(lines: lines.map(RuleBasedChatReader.readLine)))
    }

    var chat: String {
        let receipt = ReceiptParser.parse(ReceiptParserTests.warungRows)
        return ReceiptParser.insert(receipt, into: "Rani: aku nasi goreng, es jeruk\nSigit: aku mie goreng")
    }

    @Test func ordersClaimReceiptItemsAtTheReceiptPrice() {
        let bill = resolve(chat)
        let split = SplitCalculator.split(bill)

        #expect(split.shares.map(\.person) == ["Rani", "Sigit"])
        #expect(split.shares.map(\.total) == [38_115, 26_565])
    }

    @Test func whatNobodyClaimedWaitsWithNoOwners() {
        let bill = resolve(chat)
        let unclaimed = bill.unclaimedItems

        #expect(unclaimed.count == 1)
        #expect(unclaimed.first?.name.lowercased() == "es jeruk")
        #expect(unclaimed.first?.quantity == 2)
        #expect(unclaimed.first?.lineTotal == 16_000)

        let issues = BillChecker.issues(in: bill, split: SplitCalculator.split(bill), lines: ChatPreprocessor.lines(from: chat))
        #expect(issues.map(\.id) == ["unclaimed"])
    }

    @Test func claimingTheRestMatchesTheReceiptTotal() throws {
        var bill = resolve(chat)
        let index = try #require(bill.items.firstIndex { $0.owners.isEmpty })
        bill.items[index].owners = ["Rani", "Sigit"]
        let split = SplitCalculator.split(bill)

        #expect(split.total == 83_160)
        #expect(split.shares.map(\.total) == [47_355, 35_805])
        #expect(BillChecker.issues(in: bill, split: split, lines: ChatPreprocessor.lines(from: chat)).isEmpty)
    }

    @Test func aReceiptOnItsOwnListsEveryItemAsUnclaimed() {
        let receipt = ReceiptParser.parse(ReceiptParserTests.warungRows)
        let bill = resolve(ReceiptParser.insert(receipt, into: ""))

        #expect(bill.unclaimedItems.map(\.quantity) == [1, 1, 3])
        #expect(bill.people.isEmpty)
        #expect(bill.fees.servicePercent == 5)
        #expect(bill.statedTotal == 83_160)
    }
}
