//
//  ChatReader.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// The seam between the ViewModel and whatever reads the chat.
/// Remote, on-device, rule-based and mock readers all conform, so swapping one for another changes nothing above this line.
nonisolated protocol ChatReader: Sendable {
    /// Reads every line, in order. Throws `ChatReaderError`, or `CancellationError` when the task is cancelled.
    func read(_ lines: [ChatLine]) async throws -> ReaderResult
}

nonisolated struct ReaderResult: Hashable, Sendable {
    var reading: ChatReading
    var source: ReadSource
    var duration: Duration
    /// Set by FallbackChatReader when an earlier reader failed, so the app can say why.
    var fellBackBecause: UnavailableReason? = nil
}

nonisolated enum ChatReaderError: Error, Hashable, Sendable {
    /// Too many lines or characters. Shown as `tooLong`; the chain doesn't fall back and nothing is retried.
    case inputTooLarge(lineLimit: Int)
    /// This reader can't answer right now. The chain tries the next reader; the banner can say why.
    case unavailable(UnavailableReason)

    var shouldFallBack: Bool {
        if case .unavailable = self { return true }
        return false
    }
}

nonisolated enum UnavailableReason: Hashable, Sendable {
    /// Connection refused, Mac asleep or off the network, wrong IP.
    case macUnreachable
    /// iOS Local Network permission is off for the app (real iPhone only).
    case localNetworkDenied
    /// Some other network failure; the URLError code is kept for the debug note.
    case networkError(code: Int)
    /// The backend is up but Ollama isn't.
    case modelNotRunning
    /// The model isn't pulled on the Mac.
    case modelNotInstalled
    case timedOut
    /// The model or the server answered something unusable.
    case badOutput
    /// The backend speaks a different contract version.
    case incompatibleServer(schemaVersion: Int)
    /// X-API-Token missing or wrong.
    case unauthorized
    case serverError(code: String)
}
