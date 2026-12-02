//
//  MockChatReader.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// The dummy reader: replays Sahabat-AI's recorded readings for the sample chats, and reads any other line with the rule-based parser.
/// It can also pretend to be slow or offline, so every loading and error state can be checked in the simulator.
nonisolated struct MockChatReader: ChatReader {
    var delay: Duration = .milliseconds(700)
    /// When set, every read fails with this reason, like a Mac that can't be reached.
    var failure: UnavailableReason?
    var maxLines = BackendConfig.localhost.maxLines

    func read(_ lines: [ChatLine]) async throws -> ReaderResult {
        if lines.count > maxLines {
            throw ChatReaderError.inputTooLarge(lineLimit: maxLines)
        }
        if delay > .zero {
            try await Task.sleep(for: delay)
        }
        if let failure {
            throw ChatReaderError.unavailable(failure)
        }
        let readings = lines.map { RecordedReadings.reading(for: $0) ?? RuleBasedChatReader.readLine($0) }
        return ReaderResult(reading: ChatReading(lines: readings), source: .dummy, duration: delay)
    }
}

/// A reader that always fails, for the "every reader failed" scenario.
nonisolated struct UnavailableChatReader: ChatReader {
    var reason: UnavailableReason

    func read(_ lines: [ChatLine]) async throws -> ReaderResult {
        throw ChatReaderError.unavailable(reason)
    }
}
