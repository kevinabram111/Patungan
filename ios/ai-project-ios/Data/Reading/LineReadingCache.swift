//
//  LineReadingCache.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Remembers each line's reading by its sender and text, so an edit only sends the lines that changed.
nonisolated struct LineReadingCache: Sendable {
    private var readings: [String: LineReading] = [:]

    var count: Int { readings.count }

    func reading(for line: ChatLine) -> LineReading? {
        guard var reading = readings[Self.key(for: line)] else { return nil }
        reading.line = line.number
        return reading
    }

    /// The lines that have never been read in their current form.
    func missing(in lines: [ChatLine]) -> [ChatLine] {
        lines.filter { readings[Self.key(for: $0)] == nil }
    }

    mutating func store(_ reading: ChatReading, for lines: [ChatLine]) {
        let byNumber = Dictionary(reading.lines.map { ($0.line, $0) }, uniquingKeysWith: { first, _ in first })
        for line in lines {
            if let lineReading = byNumber[line.number] {
                readings[Self.key(for: line)] = lineReading
            }
        }
    }

    /// Moves a sender's readings to their new name, so renaming someone doesn't send their lines to the reader again.
    mutating func renameSender(_ old: String, to new: String) {
        let prefix = old + "|"
        for (key, reading) in readings where key.hasPrefix(prefix) {
            readings.removeValue(forKey: key)
            readings[new + "|" + key.dropFirst(prefix.count)] = reading
        }
    }

    mutating func removeAll() {
        readings.removeAll()
    }

    static func key(for line: ChatLine) -> String {
        "\(line.sender ?? "")|\(line.text)"
    }
}
