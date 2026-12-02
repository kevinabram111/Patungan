//
//  BillSplitViewModelTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

@Suite("BillSplitViewModel")
struct BillSplitViewModelTests {
    func makeViewModel(_ scenario: DummyScenario = .normal) -> BillSplitViewModel {
        let defaults = UserDefaults(suiteName: "patungan-tests-\(UUID().uuidString)")!
        ReaderSettings(mode: .dummy, scenario: scenario).save(to: defaults)
        return BillSplitViewModel(dependencies: .live, defaults: defaults, debounce: .milliseconds(50))
    }

    var workedExample: SampleChat { SampleChats.all.first { $0.id == "core-01" }! }

    @Test func readsTheWorkedExampleWithDummyData() async {
        let viewModel = makeViewModel()
        viewModel.loadSample(workedExample)
        await viewModel.read().value

        #expect(viewModel.readState == .done(.dummy))
        #expect(viewModel.split.shares.map(\.total) == [63_525, 53_130, 60_060])
        #expect(viewModel.showingResult)
        #expect(viewModel.foldedPath == [.result])
    }

    @Test func aMacThatIsOfflineFallsBackToTheRules() async {
        let viewModel = makeViewModel(.macOffline)
        viewModel.loadSample(workedExample)
        await viewModel.read().value

        #expect(viewModel.readState == .fellBack(.rules, reason: .macUnreachable))
        #expect(viewModel.hasSplit)
    }

    @Test func everyReaderFailingKeepsTheChat() async {
        let viewModel = makeViewModel(.allFail)
        viewModel.loadSample(workedExample)
        await viewModel.read().value

        #expect(viewModel.readState == .failed(.macUnreachable))
        #expect(viewModel.chatText == workedExample.text)
        #expect(!viewModel.hasSplit)
    }

    @Test func aLongChatIsNotSent() async {
        let viewModel = makeViewModel()
        viewModel.paste((1...81).map { "A: kopi \($0)rb" }.joined(separator: "\n"))
        await viewModel.read().value

        #expect(viewModel.readState == .tooLong(limit: 80))
    }

    @Test func chitChatHasNoOrders() async {
        let viewModel = makeViewModel()
        viewModel.paste("Andi: halo\nBudi: wkwk")
        await viewModel.read().value

        #expect(viewModel.readState == .noOrders)
        #expect(!viewModel.showingResult)
    }

    @Test func cancellingAReadKeepsTheChat() async {
        let viewModel = makeViewModel(.slow)
        viewModel.loadSample(workedExample)
        let task = viewModel.read()
        viewModel.cancelRead()
        await task.value

        #expect(viewModel.readState == .idle)
        #expect(!viewModel.hasSplit)
        #expect(viewModel.chatText == workedExample.text)
    }

    @Test func anEditedPriceSurvivesRereadAll() async throws {
        let viewModel = makeViewModel()
        viewModel.loadSample(workedExample)
        await viewModel.read().value
        var pizza = try #require(viewModel.bill.items.first { $0.name == "pizza" })
        pizza.lineTotal = 120_000
        viewModel.update(pizza)

        await viewModel.rereadAll().value

        #expect(viewModel.bill.items.first { $0.name == "pizza" }?.lineTotal == 120_000)
    }

    @Test func typingRereadsOnlyTheChangedLine() async throws {
        let viewModel = makeViewModel()
        viewModel.loadSample(workedExample)
        await viewModel.read().value

        viewModel.chatText = workedExample.text.replacingOccurrences(of: "mie ayam 22rb", with: "mie ayam 30rb")
        viewModel.chatTextDidChange()
        try await Task.sleep(for: .seconds(1.5))

        #expect(viewModel.bill.items.first { $0.name == "mie ayam" }?.lineTotal == 30_000)
        #expect(viewModel.readState == .done(.dummy))
    }

    @Test func userFeesStayWhenTheChatIsReadAgain() async {
        let viewModel = makeViewModel()
        viewModel.loadSample(workedExample)
        await viewModel.read().value
        var fees = viewModel.fees
        fees.delivery = 15_000
        viewModel.fees = fees

        await viewModel.rereadAll().value

        #expect(viewModel.bill.fees.delivery == 15_000)
    }

    @Test func theSummaryStartsWithTheBillName() async {
        let viewModel = makeViewModel()
        viewModel.loadSample(workedExample)
        await viewModel.read().value
        viewModel.renameBill("  Makan bareng  ")

        #expect(viewModel.summaryText().hasPrefix("Makan bareng\nAndi: Rp63.525"))
        viewModel.renameBill("")
        #expect(viewModel.billName == BillSplitViewModel.defaultBillName())
    }

    @Test func theDefaultNameFollowsTheTimeOfDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
        func name(atHour hour: Int) throws -> String {
            let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 22, hour: hour)))
            return BillSplitViewModel.defaultBillName(at: date, calendar: calendar)
        }
        #expect(try name(atHour: 8) == "Sarapan")
        #expect(try name(atHour: 12) == "Makan siang")
        #expect(try name(atHour: 16) == "Ngemil sore")
        #expect(try name(atHour: 20) == "Makan malam")
    }

    @Test func switchingToTheBackendIsSaved() {
        let defaults = UserDefaults(suiteName: "patungan-tests-\(UUID().uuidString)")!
        let viewModel = BillSplitViewModel(dependencies: .live, defaults: defaults)
        viewModel.setMode(.backend)
        #expect(ReaderSettings.load(from: defaults).mode == .backend)
    }
}
