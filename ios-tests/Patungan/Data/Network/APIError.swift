//
//  APIError.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// Everything APIClient can throw, apart from CancellationError.
nonisolated enum APIError: Error, Hashable, Sendable {
    /// The backend answered with its error envelope.
    case server(status: Int, code: ServerErrorCode, message: String, retryable: Bool)
    /// A non-2xx answer without the envelope: something else is listening on that port, or a proxy answered.
    case unexpectedStatus(Int)
    /// The request never got an answer.
    case transport(TransportFailure)
    /// A 2xx answer the app couldn't decode.
    case decoding(String)
}

/// The backend's error codes (app/core/errors.py). Unknown codes are kept as they are.
nonisolated struct ServerErrorCode: RawRepresentable, Hashable, Sendable {
    let rawValue: String

    static let modelUnavailable = ServerErrorCode(rawValue: "model_unavailable")
    static let modelNotInstalled = ServerErrorCode(rawValue: "model_not_installed")
    static let modelTimeout = ServerErrorCode(rawValue: "model_timeout")
    static let invalidModelOutput = ServerErrorCode(rawValue: "invalid_model_output")
    static let inputTooLarge = ServerErrorCode(rawValue: "input_too_large")
    static let validationError = ServerErrorCode(rawValue: "validation_error")
    static let unauthorized = ServerErrorCode(rawValue: "unauthorized")
    static let internalError = ServerErrorCode(rawValue: "internal_error")
}

nonisolated enum TransportFailure: Hashable, Sendable {
    /// Refused, no route, host not found, connection dropped.
    case unreachable
    case timedOut
    /// iOS blocked the request because Local Network permission is off.
    case localNetworkDenied
    case other(code: Int)

    init(_ error: URLError) {
        switch error.code {
        case .timedOut:
            self = .timedOut
        case .notConnectedToInternet where Self.isLocalNetworkDenial(error):
            self = .localNetworkDenied
        case .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed, .networkConnectionLost,
             .notConnectedToInternet, .internationalRoamingOff, .dataNotAllowed:
            self = .unreachable
        default:
            self = .other(code: error.code.rawValue)
        }
    }

    /// Apple has no public flag for this.
    /// When Local Network permission is off, the error is "not connected to internet" and its network path says "Local network prohibited".
    /// That text is the best signal there is.
    private static func isLocalNetworkDenial(_ error: URLError) -> Bool {
        let texts = [String(describing: error as NSError)] + error.userInfo.values.map { String(describing: $0) }
        return texts.contains { $0.localizedCaseInsensitiveContains("local network prohibited") }
    }
}
