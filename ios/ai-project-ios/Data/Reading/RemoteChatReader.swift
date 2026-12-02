//
//  RemoteChatReader.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// Reads a chat with Sahabat-AI through the FastAPI backend on the Mac (patungan-backend).
///
/// Each read is two calls:
/// - A quick GET /v1/health (3 s), so a sleeping Mac or a wrong IP fails fast and the chain falls back in seconds.
/// - POST /v1/readings (up to 60 s).
///
/// Every failure becomes a `ChatReaderError`:
/// - `.inputTooLarge` for an oversized chat.
/// - `.unavailable(reason)` for everything the next reader should handle.
nonisolated struct RemoteChatReader: ChatReader {
    let client: APIClient
    private let makeRequestID: @Sendable () -> String

    init(client: APIClient, makeRequestID: @escaping @Sendable () -> String = { UUID().uuidString }) {
        self.client = client
        self.makeRequestID = makeRequestID
    }

    private var config: BackendConfig { client.config }

    func read(_ lines: [ChatLine]) async throws -> ReaderResult {
        let started = ContinuousClock.now
        // The ViewModel keeps Split disabled for an empty chat; if one gets here anyway, nothing is sent.
        guard !lines.isEmpty else {
            return ReaderResult(reading: ChatReading(lines: []), source: .server(model: ""), duration: .zero)
        }
        try checkSize(lines)
        try await preflight()

        let requestID = makeRequestID()
        let endpoint = try Endpoints.readings(ReadingRequestDTO(requestId: requestID, chatLines: lines), config)
        let response: ReadingResponseDTO
        do {
            response = try await client.send(endpoint)
        } catch let error as APIError {
            throw Self.readerError(for: error, lineLimit: config.maxLines)
        }
        guard response.requestId == requestID else { throw ChatReaderError.unavailable(.badOutput) }

        return ReaderResult(
            reading: response.reading(for: lines),
            source: .server(model: response.model),
            duration: ContinuousClock.now - started
        )
    }

    /// For the reader status chip, on launch and when the app comes back to the foreground. Never throws.
    func health() async -> ServerHealth {
        do {
            let dto = try await client.send(Endpoints.health(config))
            guard dto.schemaVersion == config.schemaVersion else {
                return .incompatible(schemaVersion: dto.schemaVersion)
            }
            return dto.modelReady ? .ready(model: dto.model) : .notReady(model: dto.model, detail: dto.detail)
        } catch let error as APIError {
            return .unreachable(Self.healthReason(for: error))
        } catch {
            return .unreachable(.macUnreachable)
        }
    }

    // MARK: - Steps

    /// Same limits as the backend (it counts message text only), so an oversized chat is never sent.
    func checkSize(_ lines: [ChatLine]) throws {
        let characters = lines.reduce(0) { $0 + $1.text.unicodeScalars.count }
        if lines.count > config.maxLines || characters > config.maxCharacters {
            throw ChatReaderError.inputTooLarge(lineLimit: config.maxLines)
        }
    }

    /// Fails fast when the Mac can't be reached or speaks another contract version.
    /// A model that isn't ready yet doesn't stop the read, because the server loads it on the first request or answers with a precise error.
    private func preflight() async throws {
        let health: HealthDTO
        do {
            health = try await client.send(Endpoints.health(config))
        } catch let error as APIError {
            throw ChatReaderError.unavailable(Self.healthReason(for: error))
        }
        guard health.schemaVersion == config.schemaVersion else {
            throw ChatReaderError.unavailable(.incompatibleServer(schemaVersion: health.schemaVersion))
        }
    }

    // MARK: - Error mapping

    static func readerError(for error: APIError, lineLimit: Int) -> ChatReaderError {
        if case .server(_, .inputTooLarge, _, _) = error {
            return .inputTooLarge(lineLimit: lineLimit)
        }
        return .unavailable(reason(for: error))
    }

    static func reason(for error: APIError) -> UnavailableReason {
        switch error {
        case .transport(.unreachable):
            return .macUnreachable
        case .transport(.localNetworkDenied):
            return .localNetworkDenied
        case .transport(.timedOut):
            return .timedOut
        case .transport(.other(let code)):
            return .networkError(code: code)
        case .server(_, let code, _, _):
            switch code {
            case .modelUnavailable: return .modelNotRunning
            case .modelNotInstalled: return .modelNotInstalled
            case .modelTimeout: return .timedOut
            case .invalidModelOutput: return .badOutput
            case .unauthorized: return .unauthorized
            default: return .serverError(code: code.rawValue)
            }
        case .unexpectedStatus(let status):
            return .serverError(code: "http_\(status)")
        case .decoding:
            return .badOutput
        }
    }

    /// Health answers within milliseconds when the Mac is up, so a health timeout means the Mac is unreachable.
    private static func healthReason(for error: APIError) -> UnavailableReason {
        if case .transport(.timedOut) = error { return .macUnreachable }
        return reason(for: error)
    }
}

/// What the reader status chip shows.
nonisolated enum ServerHealth: Hashable, Sendable {
    case ready(model: String)
    /// Reachable, but Ollama is down, the model isn't pulled, or it hasn't loaded yet (`detail` says which).
    case notReady(model: String, detail: String?)
    case incompatible(schemaVersion: Int)
    case unreachable(UnavailableReason)
}
