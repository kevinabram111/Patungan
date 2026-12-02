//
//  ScreenshotChatParserTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

@Suite("ScreenshotChatParser")
struct ScreenshotChatParserTests {
    @Test func readsSendersOwnMessagesAndContinuationsAndSkipsQuotes() {
        #expect(ScreenshotChatParser.chatLines(from: PhotoFixtures.groupChat) == PhotoFixtures.groupChatLines)
    }

    @Test func readsAGroupWithContactRowsForwardedBubblesAndAMemberList() {
        #expect(ScreenshotChatParser.chatLines(from: PhotoFixtures.groupChatWithContacts)
                == PhotoFixtures.groupChatWithContactsLines)
    }

    @Test func splitsAOneToOneChatByBubbleSideAndNamesThePartnerFromTheHeader() {
        #expect(ScreenshotChatParser.chatLines(from: PhotoFixtures.oneToOneChat) == PhotoFixtures.oneToOneChatLines)
        #expect(PhotoImporter.kind(of: TextRow.rows(from: PhotoFixtures.oneToOneChat)) == .chat)
    }

    @Test func aOneToOneChatWithoutItsHeaderCallsThePartnerTeman() {
        // Cropped below the header: the status bar, "Mami" and the call bubbles are gone.
        let cropped = PhotoFixtures.oneToOneChat.filter { $0.midY < 0.98 - 6.5 * 0.035 }
        let lines = ScreenshotChatParser.chatLines(from: cropped)

        #expect(lines.first == "Aku: Mi, ku pesen gofood yaa")
        #expect(lines.contains("Teman: Oke, mami pesen nasgor seafood 32rb yaa"))
        #expect(!lines.contains { $0.hasPrefix("Mami:") })
    }

    @Test func tellsAChatFromAReceipt() {
        #expect(PhotoImporter.kind(of: TextRow.rows(from: PhotoFixtures.groupChat)) == .chat)
        #expect(PhotoImporter.kind(of: TextRow.rows(from: PhotoFixtures.receipt(ReceiptParserTests.warungRows))) == .receipt)
    }

    @Test(arguments: [
        ("aku bakso 20rb 12.03 ✓✓", "aku bakso 20rb", true),
        ("oke 9:41 PM", "oke", true),
        ("Dibaca 12.31 aku bakso 20rb", "aku bakso 20rb", true),
        ("es teh 15rb Diedit 12.10", "es teh 15rb", true),
        ("es teh 12.000", "es teh 12.000", false),
        ("makan jam 12.30 ya", "makan jam 12.30 ya", false),
        ("Mi, ku pesen gofood yaa 20.00 J/", "Mi, ku pesen gofood yaa", true),
        ("Ongkir ceban, ada diskon 15rb 2002MI", "Ongkir ceban, ada diskon 15rb", true),
        ("aku beli air 1500ml", "aku beli air 1500ml", false),
    ])
    func removesMessageTimes(row: String, text: String, endsBubble: Bool) {
        let result = ScreenshotChatParser.stripTime(row)
        #expect(result.text == text)
        #expect(result.endsBubble == endsBubble)
    }

    @Test(arguments: [
        ("Budi", "Budi"), ("Budi Santoso", "Budi Santoso"), ("~ Rina", "Rina"), ("José", "Jose"),
        ("~ Fajar +62 812-1111-2222", "Fajar"), ("+62 812-1111-2222 ~Fajar", "Fajar"),
        ("~ Hana Putri I +62 822-7777-8888", "Hana Putri I"), ("Fajar 62 812-1111-2222", "Fajar"),
    ])
    func readsNames(row: String, name: String) {
        var contacts: [String: String] = [:]
        #expect(ScreenshotChatParser.senderName(row, known: [], contacts: &contacts) == name)
    }

    @Test(arguments: ["aku mau", "Oke", "Siap Bos", "Bakso 20rb", "Nasi Goreng Spesial Pedas", "Fyi", "Forwarded",
                      "nomornya 0812 3456 7890 ya kak", "transfer ke sini aja ya 081234567890"])
    func doesNotMistakeMessagesForNames(row: String) {
        var contacts: [String: String] = [:]
        #expect(ScreenshotChatParser.senderName(row, known: [], contacts: &contacts) == nil)
    }

    @Test func givesPhoneNumbersALetterName() {
        var contacts: [String: String] = [:]
        let first = ScreenshotChatParser.senderName("+62 812-3456-7890", known: [], contacts: &contacts)
        let again = ScreenshotChatParser.senderName("+62 812-3456-7890", known: [], contacts: &contacts)
        let second = ScreenshotChatParser.senderName("+62 813-1111-2222", known: [], contacts: &contacts)

        #expect(first == "Kontak A")
        #expect(again == "Kontak A")
        #expect(second == "Kontak B")
    }

    @Test func joinsAWrappedMessageButKeepsShortPricedLinesApart() {
        let lines = ScreenshotChatParser.joinWrappedRows([
            .init(text: "aku mau nasi goreng spesial", width: 0.4), .init(text: "pedas 25rb", width: 0.2),
            .init(text: "es teh 5rb", width: 0.2),
        ])
        #expect(lines == ["aku mau nasi goreng spesial pedas 25rb", "es teh 5rb"])
    }

    @Test func joinsTheTailOfAWideRowEvenAfterAPrice() {
        let lines = ScreenshotChatParser.joinWrappedRows([
            .init(text: "Oke, mami pesen nasgor seafood 32rb", width: 0.68), .init(text: "yaa", width: 0.1),
        ])
        #expect(lines == ["Oke, mami pesen nasgor seafood 32rb yaa"])
    }

    @Test(arguments: [("Mami ❤️", "Mami"), ("mama", "Mama"), ("José Ramírez", "Jose Ramirez"), ("Budi Santoso Putra Jaya", "Budi Santoso Putra")])
    func cleansNames(text: String, name: String) {
        #expect(ScreenshotChatParser.cleanName(text) == name)
    }

    @Test func anOverlappingScreenshotAddsOnlyTheNewMessages() throws {
        var chat = try #require(PhotoImporter.add(PhotoFixtures.groupChat, to: ""))
        chat = try #require(PhotoImporter.add(PhotoFixtures.groupChatScrolled, to: chat))

        #expect(chat.split(separator: "\n").map(String.init) == PhotoFixtures.groupChatLines + [
            "Tono: aku es teh 5rb", "Rina: aku mie ayam 18rb",
        ])
    }

    @Test func aOneToOneScreenshotComesToTwoPeople() throws {
        let chat = try #require(PhotoImporter.add(PhotoFixtures.oneToOneChat, to: ""))
        let lines = ChatPreprocessor.lines(from: chat)
        let bill = OrderResolver.resolve(lines, ChatReading(lines: lines.map(RuleBasedChatReader.readLine)))

        #expect(Set(bill.people) == ["Aku", "Mami"])
        #expect(bill.items.contains { $0.name.lowercased().contains("nasgor") && $0.owners == ["Mami"] })
        #expect(bill.items.contains { $0.name.lowercased().contains("ayam geprek") && $0.owners == ["Aku"] })
        // "Eh ga jdi kerupuk deh" cancels Mami's kerupuk, even in shorthand.
        #expect(!bill.items.contains { $0.name.lowercased().contains("kerupuk") })
        // "Es teh 2 buat kita berdua 16k" is 16k for both, shared.
        let esTeh = try #require(bill.items.first { $0.name.lowercased().contains("es teh") })
        #expect(esTeh.lineTotal == 16_000)
        #expect(Set(esTeh.owners) == ["Aku", "Mami"])
    }

    @Test func aGroupScreenshotComesToTheRightPeople() throws {
        let chat = try #require(PhotoImporter.add(PhotoFixtures.groupChatWithContacts, to: ""))
        let lines = ChatPreprocessor.lines(from: chat)
        let bill = OrderResolver.resolve(lines, ChatReading(lines: lines.map(RuleBasedChatReader.readLine)))

        #expect(Set(bill.people) == ["Fajar", "Gita Ayu", "Aku", "Indra"])
        // "level 3" is how spicy, not how many.
        let geprek = try #require(bill.items.first { $0.name.lowercased().contains("geprek") })
        #expect(geprek.owners == ["Indra"])
        #expect(geprek.quantity == 1)
        #expect(geprek.lineTotal == 20_000)
    }

    @Test func aScreenshotComesToTheRightShares() throws {
        let chat = try #require(PhotoImporter.add(PhotoFixtures.groupChat, to: ""))
        let lines = ChatPreprocessor.lines(from: chat)
        let bill = OrderResolver.resolve(lines, ChatReading(lines: lines.map(RuleBasedChatReader.readLine)))
        let split = SplitCalculator.split(bill)

        #expect(split.shares.map(\.person) == ["Budi", "Sasa", "Aku", "Tono"])
        #expect(split.shares.map(\.total) == [30_000, 30_000, 20_000, 30_000])
        #expect(bill.unclaimedItems.isEmpty)
    }

    @Test func aReceiptStaysOnTopOfScreenshotsInEitherOrder() throws {
        let receipt = PhotoFixtures.receipt(ReceiptParserTests.warungRows)
        var chat = try #require(PhotoImporter.add(receipt, to: ""))
        chat = try #require(PhotoImporter.add(PhotoFixtures.groupChat, to: chat))

        #expect(chat.hasPrefix("Struk\nNasi Goreng 25.000"))
        #expect(chat.contains("Total 83.160\n\nBudi: aku nasi goreng 25rb"))

        let rescanned = try #require(PhotoImporter.add(receipt, to: chat))
        #expect(rescanned == chat)
    }
}
