//
//  RemoteChatReaderTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

@Suite("RemoteChatReader")
struct RemoteChatReaderTests {
    let chat = [
        ChatLine(number: 1, sender: "Budi", text: "aku ayam geprek 18rb"),
        ChatLine(number: 2, sender: "Caca", text: "samain kayak Budi"),
        ChatLine(number: 3, sender: nil, text: "Service 5%"),
    ]

    // MARK: Happy path

    @Test func readsEveryLineAndNamesTheModel() async throws {
        let stub = StubBackend(readings: .reading(lines: [
            .line(1, [.item("ayam geprek", 1, "18rb")]),
            .line(2, sameAs: "Budi"),
            .line(3),
        ], model: "sahabat-ai-9b"))
        let (reader, log) = stub.makeReader()

        let result = try await reader.read(chat)

        #expect(result.source == .server(model: "sahabat-ai-9b"))
        #expect(result.reading.lines.map(\.line) == [1, 2, 3])
        #expect(result.reading.lines[0].items == [
            ItemReading(name: "ayam geprek", quantity: 1, priceText: "18rb", priceIsForAllUnits: false, forNames: []),
        ])
        #expect(result.reading.lines[1].sameAs == "Budi")
        #expect(log.paths == ["/v1/health", "/v1/readings"])
    }

    @Test func sendsTheContractShape() async throws {
        let (reader, log) = StubBackend(readings: .reading(lines: [])).makeReader(requestID: "abc")
        _ = try await reader.read(chat)

        let post = try #require(log.entries.last)
        #expect(post.headers["Content-Type"] == "application/json")
        #expect(post.headers["X-API-Token"] == nil)
        let sent = try JSONDecoder().decode(ReadingRequestDTO.self, from: try #require(post.body))
        #expect(sent.requestId == "abc")
        #expect(sent.lines.map(\.sender) == ["Budi", "Caca", nil])
        #expect(sent.lines.map(\.text) == chat.map(\.text))
    }

    @Test func sendsTheTokenWhenOneIsSet() async throws {
        let (reader, log) = StubBackend(token: "s3cret").makeReader()
        _ = try await reader.read(chat)
        #expect(log.entries.allSatisfy { $0.headers["X-API-Token"] == "s3cret" })
    }

    @Test func guardsAgainstAnUntidyAnswer() async throws {
        let stub = StubBackend(readings: .reading(lines: [
            .line(1, [.item("  bakso  ", 0, ""), .item("   ", 1, "5rb")], cancels: [" "], sameAs: ""),
            .line(1, [.item("duplicate")]),
            .line(99, [.item("nobody asked")]),
        ]))
        let reading = try await stub.makeReader().0.read(chat).reading

        #expect(reading.lines[0] == LineReading(line: 1, items: [
            ItemReading(name: "bakso", quantity: 1, priceText: nil, priceIsForAllUnits: false, forNames: []),
        ], cancels: [], sameAs: nil))
        #expect(reading.lines[1] == .empty(line: 2))
        #expect(reading.lines[2] == .empty(line: 3))
    }

    @Test func emptyChatSendsNothing() async throws {
        let (reader, log) = StubBackend().makeReader()
        let result = try await reader.read([])
        #expect(result.reading.lines.isEmpty)
        #expect(log.entries.isEmpty)
    }

    // MARK: Too long: shown as tooLong, never a fallback

    @Test func tooManyLinesIsRejectedBeforeAnythingIsSent() async throws {
        var stub = StubBackend()
        stub.configure = { $0.maxLines = 2 }
        let (reader, log) = stub.makeReader()

        await #expect(throws: ChatReaderError.inputTooLarge(lineLimit: 2)) { try await reader.read(chat) }
        #expect(log.entries.isEmpty)
    }

    @Test func tooManyCharactersIsRejectedBeforeAnythingIsSent() async throws {
        var stub = StubBackend()
        stub.configure = { $0.maxCharacters = 10 }
        let (reader, log) = stub.makeReader()

        await #expect(throws: ChatReaderError.inputTooLarge(lineLimit: 80)) { try await reader.read(chat) }
        #expect(log.entries.isEmpty)
    }

    @Test func serverSideTooLargeIsNotAFallback() async throws {
        let reader = StubBackend(readings: StubBackend.envelope("input_too_large", status: 413, retryable: false)).makeReader().0
        await #expect(throws: ChatReaderError.inputTooLarge(lineLimit: 80)) { try await reader.read(chat) }
    }

    // MARK: Server errors -> fallback reasons

    nonisolated static let serverErrors: [(code: String, status: Int, reason: UnavailableReason)] = [
        ("model_unavailable", 503, .modelNotRunning),
        ("model_not_installed", 503, .modelNotInstalled),
        ("model_timeout", 504, .timedOut),
        ("invalid_model_output", 502, .badOutput),
        ("unauthorized", 401, .unauthorized),
        ("validation_error", 422, .serverError(code: "validation_error")),
        ("internal_error", 500, .serverError(code: "internal_error")),
        ("something_new", 500, .serverError(code: "something_new")),
    ]

    @Test(arguments: serverErrors)
    func serverErrorsFallBackWithTheirReason(code: String, status: Int, reason: UnavailableReason) async throws {
        let reader = StubBackend(readings: StubBackend.envelope(code, status: status)).makeReader().0
        await #expect(throws: ChatReaderError.unavailable(reason)) { try await reader.read(chat) }
    }

    @Test func anAnswerWithoutTheEnvelopeIsAServerError() async throws {
        let reader = StubBackend(readings: .json(status: 404, Data("<html>Not Found</html>".utf8))).makeReader().0
        await #expect(throws: ChatReaderError.unavailable(.serverError(code: "http_404"))) { try await reader.read(chat) }
    }

    @Test func anUndecodableAnswerIsBadOutput() async throws {
        let reader = StubBackend(readings: .json(status: 200, Data(#"{"lines": "nope"}"#.utf8))).makeReader().0
        await #expect(throws: ChatReaderError.unavailable(.badOutput)) { try await reader.read(chat) }
    }

    @Test func anAnswerForAnotherRequestIsDropped() async throws {
        let other = ReadingResponseDTO(requestId: "someone-else", lines: [], model: "m", promptVersion: "v3", durationMs: 1)
        let reader = StubBackend(readings: .json(status: 200, StubBackend.encode(other))).makeReader(requestID: "mine").0
        await #expect(throws: ChatReaderError.unavailable(.badOutput)) { try await reader.read(chat) }
    }

    // MARK: Network failures

    @Test func aRefusedConnectionFailsAtTheHealthCheck() async throws {
        let (reader, log) = StubBackend(health: StubBackend.failing(.cannotConnectToHost)).makeReader()
        await #expect(throws: ChatReaderError.unavailable(.macUnreachable)) { try await reader.read(chat) }
        #expect(log.paths == ["/v1/health"])
    }

    @Test func aHealthTimeoutMeansTheMacIsUnreachable() async throws {
        let reader = StubBackend(health: StubBackend.failing(.timedOut)).makeReader().0
        await #expect(throws: ChatReaderError.unavailable(.macUnreachable)) { try await reader.read(chat) }
    }

    @Test func aReadingTimeoutIsATimeout() async throws {
        let reader = StubBackend(readings: StubBackend.failing(.timedOut)).makeReader().0
        await #expect(throws: ChatReaderError.unavailable(.timedOut)) { try await reader.read(chat) }
    }

    @Test func otherNetworkErrorsKeepTheirCode() async throws {
        let reader = StubBackend(readings: StubBackend.failing(.badServerResponse)).makeReader().0
        await #expect(throws: ChatReaderError.unavailable(.networkError(code: URLError.Code.badServerResponse.rawValue))) {
            try await reader.read(chat)
        }
    }

    @Test func anotherContractVersionIsNotRead() async throws {
        var health = StubBackend.healthy
        health.schemaVersion = 2
        let (reader, log) = StubBackend(health: .json(status: 200, StubBackend.encode(health))).makeReader()
        await #expect(throws: ChatReaderError.unavailable(.incompatibleServer(schemaVersion: 2))) { try await reader.read(chat) }
        #expect(log.paths == ["/v1/health"])
    }

    @Test func aModelThatIsNotWarmYetStillGetsTheRead() async throws {
        var health = StubBackend.healthy
        health.modelReady = false
        health.detail = "Model not warmed up yet; the first reading will load it"
        let reader = StubBackend(health: .json(status: 200, StubBackend.encode(health)),
                                 readings: .reading(lines: [.line(1)])).makeReader().0
        let result = try await reader.read(chat)
        #expect(result.reading.lines.count == 3)
    }

    @Test(.timeLimit(.minutes(1)))
    func cancellingAReadCancelsTheRequest() async throws {
        let (reader, log) = StubBackend(readings: .noAnswer).makeReader()
        let chat = self.chat
        let task = Task { try await reader.read(chat) }

        // Wait until the reading request has reached the stub, so the cancel lands mid-request.
        while !log.paths.contains("/v1/readings") {
            try await Task.sleep(for: .milliseconds(10))
        }
        task.cancel()

        await #expect(throws: CancellationError.self) { try await task.value }
    }

    // MARK: Status chip

    @Test func healthReportsReady() async {
        #expect(await StubBackend().makeReader().0.health() == .ready(model: "sahabat-ai"))
    }

    @Test func healthReportsNotReadyWithTheServersReason() async {
        var health = StubBackend.healthy
        health.status = "degraded"
        health.modelReady = false
        health.detail = "Ollama is not running"
        let reader = StubBackend(health: .json(status: 200, StubBackend.encode(health))).makeReader().0
        #expect(await reader.health() == .notReady(model: "sahabat-ai", detail: "Ollama is not running"))
    }

    @Test func healthReportsUnreachableAndIncompatible() async {
        let offline = StubBackend(health: StubBackend.failing(.cannotConnectToHost)).makeReader().0
        #expect(await offline.health() == .unreachable(.macUnreachable))

        var health = StubBackend.healthy
        health.schemaVersion = 7
        let newer = StubBackend(health: .json(status: 200, StubBackend.encode(health))).makeReader().0
        #expect(await newer.health() == .incompatible(schemaVersion: 7))
    }
}

@Suite("TransportFailure")
struct TransportFailureTests {
    @Test func recognisesLocalNetworkDenial() {
        let denied = URLError(.notConnectedToInternet,
                              userInfo: ["_NSURLErrorNWPathKey": "unsatisfied (Local network prohibited), interface: en0"])
        #expect(TransportFailure(denied) == .localNetworkDenied)
        #expect(TransportFailure(URLError(.notConnectedToInternet)) == .unreachable)
    }

    @Test func groupsConnectionFailures() {
        for code: URLError.Code in [.cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .dnsLookupFailed] {
            #expect(TransportFailure(URLError(code)) == .unreachable)
        }
        #expect(TransportFailure(URLError(.timedOut)) == .timedOut)
    }
}
