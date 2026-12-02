//
//  ChatPreprocessor.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Cleans a pasted chat into numbered lines, each split into sender and message.
nonisolated enum ChatPreprocessor {
    /// Senders that mean "everyone", as in "Bareng: pizza 90rb".
    static let everyoneWords: Set<String> = ["bareng", "semua", "all", "everyone"]

    /// Drops WhatsApp timestamps and empty lines, splits "Name: message" and numbers the rest from 1.
    static func lines(from chat: String) -> [ChatLine] {
        let raw = chat.split(whereSeparator: \.isNewline)
            .map { String($0).replacing(#/^\[[^\]]*\]\s*/#, with: "") }
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return raw.enumerated().map { index, line in
            if let match = line.firstMatch(of: #/^([A-Za-z][A-Za-z'.]*(?: [A-Za-z][A-Za-z'.]*){0,2})\s*:\s*(.+)$/#) {
                return ChatLine(number: index + 1, sender: String(match.1), text: String(match.2))
            }
            return ChatLine(number: index + 1, sender: nil, text: line)
        }
    }

    static func isEveryone(_ sender: String?) -> Bool {
        sender.map { everyoneWords.contains($0.lowercased()) } ?? false
    }

    /// How a line is shown back to the user, e.g. "Budi: aku ayam geprek 18rb".
    static func display(_ line: ChatLine) -> String {
        line.sender.map { "\($0): \(line.text)" } ?? line.text
    }
}
