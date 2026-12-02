//
//  FallbackChatReader.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Tries each reader in order and returns the first answer, noting why it had to fall back.
/// A chat that is too long stops the chain, because every reader has the same limit.
nonisolated struct FallbackChatReader: ChatReader {
    let readers: [any ChatReader]

    func read(_ lines: [ChatLine]) async throws -> ReaderResult {
        var firstReason: UnavailableReason?
        for (index, reader) in readers.enumerated() {
            do {
                var result = try await reader.read(lines)
                if index > 0 {
                    result.fellBackBecause = firstReason
                }
                return result
            } catch let error as ChatReaderError {
                guard case .unavailable(let reason) = error else { throw error }
                if firstReason == nil {
                    firstReason = reason
                }
            }
        }
        throw ChatReaderError.unavailable(firstReason ?? .badOutput)
    }
}
