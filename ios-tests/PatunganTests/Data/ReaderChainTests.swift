//
//  ReaderChainTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

@Suite("FallbackChatReader")
struct FallbackChatReaderTests {
    let lines = [ChatLine(number: 1, sender: "Andi", text: "nasi goreng 25rb")]

    @Test func usesTheFirstReaderThatAnswers() async throws {
        let chain = FallbackChatReader(readers: [MockChatReader(delay: .zero), RuleBasedChatReader()])
        let result = try await chain.read(lines)
        #expect(result.source == .dummy)
        #expect(result.fellBackBecause == nil)
    }

    @Test func saysWhyItFellBack() async throws {
        let chain = FallbackChatReader(readers: [MockChatReader(delay: .zero, failure: .macUnreachable), RuleBasedChatReader()])
        let result = try await chain.read(lines)
        #expect(result.source == .rules)
        #expect(result.fellBackBecause == .macUnreachable)
    }

    @Test func failsWithTheFirstReasonWhenEveryReaderFails() async {
        let chain = FallbackChatReader(readers: [UnavailableChatReader(reason: .timedOut), UnavailableChatReader(reason: .badOutput)])
        await #expect(throws: ChatReaderError.unavailable(.timedOut)) { try await chain.read(lines) }
    }

    @Test func aChatThatIsTooLongStopsTheChain() async {
        let long = (1...81).map { ChatLine(number: $0, sender: "A", text: "kopi 10rb") }
        let chain = FallbackChatReader(readers: [MockChatReader(delay: .zero), RuleBasedChatReader()])
        await #expect(throws: ChatReaderError.inputTooLarge(lineLimit: 80)) { try await chain.read(long) }
    }
}

@Suite("LineReadingCache")
struct LineReadingCacheTests {
    @Test func onlyChangedLinesAreMissing() {
        var cache = LineReadingCache()
        let first = [ChatLine(number: 1, sender: "A", text: "kopi 10rb"), ChatLine(number: 2, sender: "B", text: "teh 5rb")]
        cache.store(ChatReading(lines: [.empty(line: 1), .empty(line: 2)]), for: first)

        let edited = [ChatLine(number: 1, sender: "A", text: "kopi 10rb"), ChatLine(number: 2, sender: "B", text: "teh 8rb")]

        #expect(cache.missing(in: edited) == [edited[1]])
        #expect(cache.reading(for: ChatLine(number: 7, sender: "A", text: "kopi 10rb"))?.line == 7)
    }
}

@Suite("RuleBasedChatReader")
struct RuleBasedChatReaderTests {
    @Test func readsTheTidyWorkedExample() throws {
        let sample = try #require(SampleChats.all.first { $0.id == "core-01" })
        let lines = ChatPreprocessor.lines(from: sample.text)
        let reading = ChatReading(lines: lines.map(RuleBasedChatReader.readLine))
        let split = SplitCalculator.split(OrderResolver.resolve(lines, reading))
        #expect(split.shares.map(\.total) == [63_525, 53_130, 60_060])
    }

    @Test func readsCancellationsAndCopies() {
        let cancel = RuleBasedChatReader.readLine(ChatLine(number: 1, sender: "Hana", text: "eh ga jadi sate, ganti soto 25rb"))
        #expect(cancel.cancels == ["sate"])
        #expect(cancel.items.map(\.name) == ["soto"])

        let copy = RuleBasedChatReader.readLine(ChatLine(number: 2, sender: "Caca", text: "samain kayak Budi"))
        #expect(copy.sameAs == "Budi")
        #expect(copy.items.isEmpty)
    }

    @Test func ignoresChitChat() {
        #expect(RuleBasedChatReader.readLine(ChatLine(number: 1, sender: "Andi", text: "guys makan siang mau pesen apa")).items.isEmpty)
        #expect(RuleBasedChatReader.readLine(ChatLine(number: 2, sender: "Lia", text: "wkwk oke gas")).items.isEmpty)
    }
}
