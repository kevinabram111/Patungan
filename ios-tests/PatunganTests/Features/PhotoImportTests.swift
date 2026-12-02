//
//  PhotoImportTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

/// A scanner that returns fixed text for each photo, or fails, without Vision.
nonisolated struct FakeTextScanner: PhotoTextScanning {
    /// The text for each photo, keyed by the photo's bytes.
    var results: [Data: [RecognizedText]] = [:]

    func scan(_ imageData: Data) async throws -> [RecognizedText] {
        guard let texts = results[imageData] else { throw PhotoScanError.noText }
        return texts
    }
}

@Suite("Scan photos")
struct PhotoImportTests {
    static let receiptPhoto = Data("receipt".utf8)
    static let chatPhoto = Data("chat".utf8)
    static let scrolledPhoto = Data("scrolled".utf8)
    static let birthdayCard = Data("card".utf8)
    static let oneToOnePhoto = Data("mami".utf8)

    func makeViewModel() -> BillSplitViewModel {
        let defaults = UserDefaults(suiteName: "patungan-tests-\(UUID().uuidString)")!
        ReaderSettings(mode: .dummy, scenario: .normal).save(to: defaults)
        var dependencies = AppDependencies.live
        dependencies.textScanner = FakeTextScanner(results: [
            Self.receiptPhoto: PhotoFixtures.receipt(ReceiptParserTests.warungRows),
            Self.chatPhoto: PhotoFixtures.groupChat,
            Self.scrolledPhoto: PhotoFixtures.groupChatScrolled,
            Self.birthdayCard: PhotoFixtures.receipt(["Selamat ulang tahun", "Love, Mama"]),
            Self.oneToOnePhoto: PhotoFixtures.oneToOneChat,
        ])
        return BillSplitViewModel(dependencies: dependencies, defaults: defaults, debounce: .milliseconds(50))
    }

    @Test func aScannedReceiptGoesAboveTheChatAndIsRead() async {
        let viewModel = makeViewModel()
        viewModel.chatText = "Rani: aku nasi goreng, es jeruk\nSigit: aku mie goreng"
        await viewModel.importPhotos([Self.receiptPhoto])

        #expect(viewModel.chatText.hasPrefix("Struk\nNasi Goreng 25.000"))
        #expect(viewModel.photoScan == .idle)
        #expect(viewModel.split.shares.map(\.total) == [38_115, 26_565])
        #expect(viewModel.bill.unclaimedItems.map(\.quantity) == [2])
        #expect(viewModel.showingResult)
    }

    @Test func twoScreenshotsOfOneChatBecomeOneChat() async {
        let viewModel = makeViewModel()
        await viewModel.importPhotos([Self.chatPhoto, Self.scrolledPhoto])

        #expect(viewModel.lines.count == 7)
        #expect(viewModel.split.shares.map(\.person) == ["Budi", "Sasa", "Aku", "Tono", "Rina"])
        #expect(viewModel.split.shares.map(\.total) == [30_000, 30_000, 20_000, 35_000, 18_000])
    }

    @Test func tickingSomeoneOnAnUnclaimedItemAddsThemToTheSplit() async throws {
        let viewModel = makeViewModel()
        await viewModel.importPhotos([Self.receiptPhoto])
        let item = try #require(viewModel.bill.unclaimedItems.first)
        viewModel.setOwners(["Dewi"], for: item)

        #expect(viewModel.bill.people == ["Dewi"])
        #expect(viewModel.bill.unclaimedItems.count == 2)
        #expect(viewModel.split.shares.map(\.person) == ["Dewi"])
    }

    @Test func aPhotoWithNothingToSplitLeavesTheChatAlone() async {
        let viewModel = makeViewModel()
        viewModel.chatText = "Rani: aku bakso 20rb"
        await viewModel.importPhotos([Self.birthdayCard])

        #expect(viewModel.photoScan == .unreadable(failed: 1, total: 1))
        #expect(viewModel.chatText == "Rani: aku bakso 20rb")

        viewModel.dismissPhotoProblem()
        #expect(viewModel.photoScan == .idle)
    }

    @Test func oneBadPhotoDoesNotStopTheOthers() async {
        let viewModel = makeViewModel()
        await viewModel.importPhotos([Self.chatPhoto, Data("blurry".utf8)])

        #expect(viewModel.photoScan == .unreadable(failed: 1, total: 2))
        #expect(viewModel.lines.count == 5)
        #expect(viewModel.hasSplit)
    }

    @Test func renamingSomeoneMovesTheirLinesAndItemsWithoutReadingAgain() async {
        let viewModel = makeViewModel()
        await viewModel.importPhotos([Self.oneToOnePhoto])
        let mamiTotal = viewModel.split.shares.first { $0.person == "Mami" }?.total

        viewModel.renamePerson("Aku", to: "kevin")

        #expect(Set(viewModel.bill.people) == ["Kevin", "Mami"])
        #expect(viewModel.chatText.hasPrefix("Kevin: Mi, ku pesen gofood yaa"))
        #expect(!viewModel.chatText.contains("Aku:"))
        #expect(viewModel.split.shares.first { $0.person == "Mami" }?.total == mamiTotal)
        #expect(viewModel.readState != .updating)
    }

    @Test func renamingKeepsWhatsAppTimestamps() {
        let chat = "[29/11/26 20.00.12] Mami: oke\n[29/11/26 20.00.30] Aku: siap\nMamipun: halo"
        let renamed = BillSplitViewModel.renamingSender("Mami", to: "Mama", in: chat)
        #expect(renamed == "[29/11/26 20.00.12] Mama: oke\n[29/11/26 20.00.30] Aku: siap\nMamipun: halo")
    }
}

@Suite("Lines tab actions")
struct LineActionTests {
    func makeViewModel(chat: String) async -> BillSplitViewModel {
        let defaults = UserDefaults(suiteName: "patungan-tests-\(UUID().uuidString)")!
        ReaderSettings(mode: .dummy, scenario: .normal).save(to: defaults)
        let viewModel = BillSplitViewModel(dependencies: .live, defaults: defaults, debounce: .milliseconds(50))
        viewModel.chatText = chat
        await viewModel.read().value
        return viewModel
    }

    static let chat = "Budi: aku bakso 20rb\n\nSasa: aku mie ayam 18rb\nTono: aku sate 30rb"

    /// Waits up to 3 s for the split to catch up; an edited line goes through the dummy reader's delay.
    func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<60 where !condition() {
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    @Test func deletingALineUpdatesTheSplitAndUndoBringsItBack() async throws {
        let viewModel = await makeViewModel(chat: Self.chat)
        #expect(viewModel.split.shares.count == 3)

        viewModel.deleteLine(2)
        try await waitUntil { viewModel.split.shares.count == 2 }
        #expect(viewModel.chatText == "Budi: aku bakso 20rb\n\nTono: aku sate 30rb")
        #expect(viewModel.split.shares.map(\.person) == ["Budi", "Tono"])
        #expect(viewModel.undo?.message == "Deleted \"Sasa: aku mie ayam 18rb\"")

        viewModel.performUndo()
        try await waitUntil { viewModel.split.shares.count == 3 }
        #expect(viewModel.chatText == Self.chat)
        #expect(viewModel.split.shares.count == 3)
        #expect(viewModel.undo == nil)
    }

    @Test func editingALineReadsItAgain() async throws {
        let viewModel = await makeViewModel(chat: Self.chat)
        viewModel.replaceLine(3, with: "Tono: aku sate 35rb")
        try await waitUntil { viewModel.split.shares.first { $0.person == "Tono" }?.total == 35_000 }

        #expect(viewModel.split.shares.first { $0.person == "Tono" }?.total == 35_000)
    }

    @Test func clearingALinesTextDeletesIt() async throws {
        let viewModel = await makeViewModel(chat: Self.chat)
        viewModel.replaceLine(1, with: "  ")
        try await waitUntil { viewModel.split.shares.count == 2 }

        #expect(viewModel.lines.count == 2)
        #expect(viewModel.undo?.message == "Deleted \"Budi: aku bakso 20rb\"")
    }

    @Test func linesAreCountedLikeTheChatAndKeepTheirTimestamps() {
        let chat = "[29/11/26 20.00] Mami: oke\n\n[29/11/26 20.01] Aku: siap\nMami: makasih"
        #expect(BillSplitViewModel.replacingLine(2, with: "Aku: siap bos", in: chat)
                == "[29/11/26 20.00] Mami: oke\n\n[29/11/26 20.01] Aku: siap bos\nMami: makasih")
        #expect(BillSplitViewModel.replacingLine(3, with: nil, in: chat) == "[29/11/26 20.00] Mami: oke\n\n[29/11/26 20.01] Aku: siap")
        #expect(BillSplitViewModel.replacingLine(4, with: nil, in: chat) == nil)
    }
}


@Suite("Split edits show on the chat side")
struct EditSyncTests {
    func makeViewModel(chat: String) async -> BillSplitViewModel {
        let defaults = UserDefaults(suiteName: "patungan-tests-\(UUID().uuidString)")!
        ReaderSettings(mode: .dummy, scenario: .normal).save(to: defaults)
        let viewModel = BillSplitViewModel(dependencies: .live, defaults: defaults, debounce: .milliseconds(50))
        viewModel.chatText = chat
        await viewModel.read().value
        return viewModel
    }

    func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<60 where !condition() {
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    @Test func pricingAnItemInTheSplitClearsItsLineAndNeedsALook() async throws {
        let viewModel = await makeViewModel(chat: "Aku: aku ayam geprek 25rb\nAku: aku martabak manis juga")
        guard case .unclear = viewModel.bill.lineStatuses[2] else {
            Issue.record("The martabak line should start without a price.")
            return
        }
        #expect(viewModel.issues.count == 1)

        var martabak = try #require(viewModel.bill.items.first { $0.lineTotal == nil })
        martabak.lineTotal = 20_000
        viewModel.update(martabak)

        #expect(viewModel.bill.lineStatuses[2] == .edited)
        #expect(viewModel.issues.isEmpty)

        // Editing another line reads the chat again; the price set in the split, and the line's mark, stay.
        viewModel.replaceLine(1, with: "Aku: aku ayam geprek 26rb")
        try await waitUntil { viewModel.split.total == 46_000 }
        #expect(viewModel.split.total == 46_000)
        #expect(viewModel.bill.lineStatuses[2] == .edited)
        #expect(viewModel.issues.isEmpty)
    }

    @Test func deletingALinesOnlyItemInTheSplitMarksTheLineChanged() async throws {
        let viewModel = await makeViewModel(chat: "Budi: aku bakso 20rb\nSasa: aku mie ayam 18rb")
        let mieAyam = try #require(viewModel.bill.items.first { $0.sourceLine == 2 })
        viewModel.delete(mieAyam)

        #expect(viewModel.bill.lineStatuses[2] == .edited)
    }

    @Test func anItemDeletedInTheSplitStaysDeletedAfterReReads() async throws {
        let viewModel = await makeViewModel(chat: "Budi: aku bakso 20rb, es teh 5rb\nSasa: aku mie ayam 18rb")
        let esTeh = try #require(viewModel.bill.items.first { $0.name.lowercased().contains("es teh") })
        viewModel.delete(esTeh)
        #expect(viewModel.split.total == 38_000)

        // Editing another line reads the chat again.
        viewModel.replaceLine(2, with: "Sasa: aku mie ayam 19rb")
        try await waitUntil { viewModel.split.total == 39_000 }
        #expect(!viewModel.bill.items.contains { $0.name.lowercased().contains("es teh") })

        // Re-read all forgets every cached reading, and the deletion still holds.
        await viewModel.rereadAll().value
        #expect(!viewModel.bill.items.contains { $0.name.lowercased().contains("es teh") })
        #expect(viewModel.split.total == 39_000)
    }

    @Test func changingTheLineBringsADeletedItemBack() async throws {
        let viewModel = await makeViewModel(chat: "Budi: aku bakso 20rb, es teh 5rb")
        let esTeh = try #require(viewModel.bill.items.first { $0.name.lowercased().contains("es teh") })
        viewModel.delete(esTeh)

        viewModel.replaceLine(1, with: "Budi: aku bakso 20rb, es teh 6rb")
        try await waitUntil { viewModel.split.total == 26_000 }
        #expect(viewModel.bill.items.contains { $0.name.lowercased().contains("es teh") })
    }

    @Test func aDeletionFollowsARename() async throws {
        let viewModel = await makeViewModel(chat: "Budi: aku bakso 20rb, es teh 5rb\nSasa: aku mie ayam 18rb")
        let esTeh = try #require(viewModel.bill.items.first { $0.name.lowercased().contains("es teh") })
        viewModel.delete(esTeh)
        viewModel.renamePerson("Budi", to: "Bambang")

        await viewModel.rereadAll().value
        #expect(!viewModel.bill.items.contains { $0.name.lowercased().contains("es teh") })
        #expect(viewModel.bill.people.contains("Bambang"))
    }
}

@Suite("Deleted items")
struct DeletedItemTests {
    @Test func aDeletedItemIsTakenOutAndItsEmptyLineMarkedChanged() {
        let lines = ChatPreprocessor.lines(from: "Budi: aku bakso 20rb\nSasa: aku mie ayam 18rb")
        var bill = OrderResolver.resolve(lines, ChatReading(lines: lines.map(RuleBasedChatReader.readLine)))
        let deleted: Set<DeletedItem> = [DeletedItem(lineKey: DeletedItem.lineKey(for: lines[1]), name: "mie ayam")]
        bill.removeDeletedItems(deleted, lines: lines)

        #expect(bill.items.count == 1)
        #expect(bill.lineStatuses[2] == .edited)
        #expect(bill.lineStatuses[1] == .parsed)
    }
}

@Suite("Undo and moving lines")
struct UndoTests {
    func makeViewModel(chat: String) async -> BillSplitViewModel {
        let defaults = UserDefaults(suiteName: "patungan-tests-\(UUID().uuidString)")!
        ReaderSettings(mode: .dummy, scenario: .normal).save(to: defaults)
        let viewModel = BillSplitViewModel(dependencies: .live, defaults: defaults, debounce: .milliseconds(50))
        viewModel.chatText = chat
        await viewModel.read().value
        return viewModel
    }

    func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<60 where !condition() {
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    @Test func undoBringsBackADeletedItemWithItsEdits() async throws {
        let viewModel = await makeViewModel(chat: "Budi: aku bakso 20rb, es teh 5rb\nSasa: aku mie ayam 18rb")
        var esTeh = try #require(viewModel.bill.items.first { $0.name.lowercased().contains("es teh") })
        esTeh.lineTotal = 6_000
        viewModel.update(esTeh)
        let edited = try #require(viewModel.bill.items.first { $0.id == esTeh.id })
        viewModel.delete(edited)
        #expect(viewModel.undo?.message == "Deleted \(edited.name)")
        #expect(viewModel.split.total == 38_000)

        viewModel.performUndo()
        #expect(viewModel.split.total == 44_000)
        #expect(viewModel.bill.lineStatuses[1] == .edited)
        #expect(viewModel.undo == nil)

        // The deletion is forgotten, so a full re-read keeps the item and its edited price.
        await viewModel.rereadAll().value
        #expect(viewModel.split.total == 44_000)
    }

    @Test func undoingALineDeleteBringsBackEditsOnThatLine() async throws {
        let viewModel = await makeViewModel(chat: "Budi: aku bakso 20rb\nSasa: aku mie ayam 18rb")
        var mieAyam = try #require(viewModel.bill.items.first { $0.sourceLine == 2 })
        mieAyam.lineTotal = 25_000
        viewModel.update(mieAyam)

        viewModel.deleteLine(2)
        try await waitUntil { viewModel.split.total == 20_000 }
        viewModel.performUndo()

        #expect(viewModel.split.total == 45_000)
        #expect(viewModel.chatText == "Budi: aku bakso 20rb\nSasa: aku mie ayam 18rb")
    }

    @Test func anEditFollowsItsLineWhenALineAboveIsDeleted() async throws {
        let viewModel = await makeViewModel(chat: "Budi: aku bakso 20rb\nSasa: aku mie ayam 18rb\nTono: aku martabak manis juga")
        var martabak = try #require(viewModel.bill.items.first { $0.lineTotal == nil })
        martabak.lineTotal = 30_000
        viewModel.update(martabak)

        viewModel.deleteLine(1)
        try await waitUntil { viewModel.split.shares.count == 2 }

        let moved = try #require(viewModel.bill.items.first { $0.name.lowercased().contains("martabak") })
        #expect(moved.sourceLine == 2)
        #expect(moved.lineTotal == 30_000)
        #expect(viewModel.bill.lineStatuses[2] == .edited)
        #expect(viewModel.issues.isEmpty)
    }

    @Test func typingInTheChatEndsTheUndo() async throws {
        let viewModel = await makeViewModel(chat: "Budi: aku bakso 20rb\nSasa: aku mie ayam 18rb")
        let mieAyam = try #require(viewModel.bill.items.first { $0.sourceLine == 2 })
        viewModel.delete(mieAyam)
        #expect(viewModel.undo != nil)

        viewModel.chatText += "\nTono: aku sate 30rb"
        viewModel.chatTextDidChange()
        #expect(viewModel.undo == nil)
    }
}

@Suite("Moving lines and the summary")
struct RemapAndSummaryTests {
    @Test func itemsAndMarksFollowTheirLinesAndDropWhenTheLineIsGone() {
        let old = ChatPreprocessor.lines(from: "Budi: aku bakso 20rb\nSasa: aku mie ayam 18rb\nTono: aku sate 30rb")
        var bill = OrderResolver.resolve(old, ChatReading(lines: old.map(RuleBasedChatReader.readLine)))
        let new = ChatPreprocessor.lines(from: "Struk\nTono: aku sate 30rb\nBudi: aku bakso 20rb")
        bill.remapLines(from: old, to: new)

        #expect(bill.items.first { $0.owners == ["Budi"] }?.sourceLine == 3)
        #expect(bill.items.first { $0.owners == ["Tono"] }?.sourceLine == 2)
        #expect(!bill.items.contains { $0.owners == ["Sasa"] })
        #expect(bill.lineStatuses[1] == nil)
    }

    @Test func theSummaryNamesWhatIsntClaimedYet() {
        let lines = ChatPreprocessor.lines(from: "Budi: aku bakso 20rb")
        let bill = OrderResolver.resolve(lines, ChatReading(lines: lines.map(RuleBasedChatReader.readLine)))
        let text = SummaryFormatter.text(for: SplitCalculator.split(bill), title: "Makan siang", unclaimedTotal: 16_000)

        #expect(text == "Makan siang\nBudi: Rp20.000\nNot claimed yet: Rp16.000\n\nTotal: Rp20.000")
    }
}

