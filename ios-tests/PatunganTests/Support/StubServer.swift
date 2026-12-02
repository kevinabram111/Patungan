//
//  StubServer.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation
@testable import PatunganCore

/// Answers URLSession requests in-process, with no network.
/// Every test registers its own host, so the suites can run in parallel without seeing each other's handlers.
nonisolated final class StubURLProtocol: URLProtocol {
    typealias Handler = @Sendable (_ request: URLRequest, _ body: Data?) throws -> (status: Int, body: Data)

    private static let lock = NSLock()
    nonisolated(unsafe) private static var handlers: [String: Handler] = [:]

    /// Thrown by a handler to leave the request unanswered, like a Mac that went to sleep mid-request.
    nonisolated struct NoAnswer: Error {}

    static func register(host: String, _ handler: @escaping Handler) {
        lock.withLock { handlers[host] = handler }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let host = url.host(),
              let handler = Self.lock.withLock({ Self.handlers[host] })
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
            return
        }
        do {
            let (status, body) = try handler(request, Self.body(of: request))
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                                           headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        } catch is NoAnswer {
            return
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    /// URLSession moves httpBody into a stream before a URLProtocol sees it.
    private static func body(of request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

/// Requests a stub received, for checking paths, headers and bodies.
nonisolated final class RequestLog: @unchecked Sendable {
    nonisolated struct Entry {
        var path: String
        var headers: [String: String]
        var body: Data?
    }

    private let lock = NSLock()
    private var storage: [Entry] = []

    func append(_ request: URLRequest, _ body: Data?) {
        let entry = Entry(path: request.url?.path() ?? "", headers: request.allHTTPHeaderFields ?? [:], body: body)
        lock.withLock { storage.append(entry) }
    }

    var entries: [Entry] { lock.withLock { storage } }
    var paths: [String] { entries.map(\.path) }
}

/// A fake patungan-backend. Health and readings each answer with a fixed reply or a thrown URLError.
nonisolated struct StubBackend {
    nonisolated enum Reply: Sendable {
        case json(status: Int, Data)
        case fail(@Sendable () -> any Error)
        /// Never answer, so the request waits until it is cancelled.
        case noAnswer
        /// Echo the request's requestId into a response with these lines (the normal case).
        case reading(lines: [LineReadingDTO], model: String = "sahabat-ai")
    }

    var health: Reply = .json(status: 200, StubBackend.encode(StubBackend.healthy))
    var readings: Reply = .reading(lines: [])
    var token: String? = nil
    var configure: (inout BackendConfig) -> Void = { _ in }

    static let healthy = HealthDTO(status: "ok", model: "sahabat-ai", modelReady: true, promptVersion: "v3",
                                   schemaVersion: 1, rawMode: true, detail: nil)

    static func encode<T: Encodable>(_ value: T) -> Data { try! JSONEncoder().encode(value) }

    /// A request that never gets an answer, e.g. `.failing(.cannotConnectToHost)`.
    static func failing(_ code: URLError.Code, userInfo: [String: String] = [:]) -> Reply {
        let raw = code.rawValue
        return .fail { URLError(URLError.Code(rawValue: raw), userInfo: userInfo) }
    }

    static func envelope(_ code: String, status: Int, retryable: Bool = true) -> Reply {
        .json(status: status, encode(ErrorEnvelopeDTO(error: .init(code: code, message: "stub", retryable: retryable))))
    }

    /// A reader wired to this fake backend, and the log of what it sent.
    func makeReader(requestID: String = "req-1") -> (RemoteChatReader, RequestLog) {
        let host = "stub-\(UUID().uuidString.lowercased()).test"
        let log = RequestLog()
        let health = self.health, readings = self.readings
        StubURLProtocol.register(host: host) { request, body in
            log.append(request, body)
            let reply = request.url?.path() == "/v1/health" ? health : readings
            switch reply {
            case .json(let status, let data):
                return (status, data)
            case .fail(let makeError):
                throw makeError()
            case .noAnswer:
                throw StubURLProtocol.NoAnswer()
            case .reading(let lines, let model):
                let sent = try JSONDecoder().decode(ReadingRequestDTO.self, from: body ?? Data())
                let response = ReadingResponseDTO(requestId: sent.requestId, lines: lines, model: model,
                                                  promptVersion: "v3", durationMs: 1)
                return (200, StubBackend.encode(response))
            }
        }
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [StubURLProtocol.self]
        var config = BackendConfig(baseURL: URL(string: "http://\(host):8000")!, apiToken: token)
        configure(&config)
        let client = APIClient(config: config, session: URLSession(configuration: sessionConfig))
        return (RemoteChatReader(client: client, makeRequestID: { requestID }), log)
    }
}

nonisolated extension LineReadingDTO {
    static func line(_ number: Int, _ items: [ItemReadingDTO] = [], cancels: [String] = [], sameAs: String? = nil) -> Self {
        LineReadingDTO(line: number, items: items, cancels: cancels, sameAs: sameAs)
    }
}

nonisolated extension ItemReadingDTO {
    static func item(_ name: String, _ quantity: Int = 1, _ price: String? = nil, forNames: [String] = []) -> Self {
        ItemReadingDTO(name: name, quantity: quantity, priceText: price, priceIsForAllUnits: false, forNames: forNames)
    }
}
