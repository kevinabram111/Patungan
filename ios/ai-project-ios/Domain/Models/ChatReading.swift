//
//  ChatReading.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// What a reader saw in a chat, one entry per line.
/// Every reader (server, on-device, rules) returns this shape, and OrderResolver turns it into a Bill.
/// Readers only copy what is written; they never decide who pays.
nonisolated struct ChatReading: Hashable, Sendable, Codable {
    var lines: [LineReading]
}

nonisolated struct LineReading: Hashable, Sendable, Codable {
    var line: Int
    /// Newly ordered in this line.
    var items: [ItemReading]
    /// For example, "ga jadi sate" gives ["sate"].
    var cancels: [String]
    /// For example, "samain kayak Budi" gives "Budi".
    var sameAs: String?

    static func empty(line: Int) -> LineReading {
        LineReading(line: line, items: [], cancels: [], sameAs: nil)
    }
}

nonisolated struct ItemReading: Hashable, Sendable, Codable {
    /// Without price or quantity.
    var name: String
    var quantity: Int
    /// Exactly as written, e.g. "@7rb". RupiahParser converts it; the model never does.
    var priceText: String?
    var priceIsForAllUnits: Bool
    /// Names written in this line ("buat Sasa").
    var forNames: [String]
}
