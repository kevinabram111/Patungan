//
//  RecognizedText.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import Foundation

/// One piece of text the scanner found, with where it sits on the photo.
/// Positions are normalised from 0 to 1, with y measured up from the bottom, as Vision reports them.
nonisolated struct RecognizedText: Hashable, Sendable {
    var text: String
    var minX: Double
    var midY: Double
    var width: Double
    var height: Double

    var maxX: Double { minX + width }
}

/// One line of a photo, read left to right, with its left and right edges.
/// The edges tell a chat screenshot's incoming bubbles (left) from the user's own (right).
nonisolated struct TextRow: Hashable, Sendable {
    var text: String
    var minX: Double
    var maxX: Double
    var midY: Double

    /// Groups the scanner's text into rows, top to bottom, each read left to right.
    /// Two pieces share a row when their centres are less than half a line height apart.
    static func rows(from texts: [RecognizedText]) -> [TextRow] {
        var groups: [[RecognizedText]] = []
        for text in texts.sorted(by: { $0.midY > $1.midY }) {
            if let last = groups.last {
                let midY = last.map(\.midY).reduce(0, +) / Double(last.count)
                let height = max(text.height, last.map(\.height).max() ?? 0)
                if abs(midY - text.midY) < height / 2 {
                    groups[groups.count - 1].append(text)
                    continue
                }
            }
            groups.append([text])
        }
        return groups.compactMap { group in
            let sorted = group.sorted { $0.minX < $1.minX }
            let text = sorted.map(\.text).joined(separator: " ")
                .split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard !text.isEmpty else { return nil }
            return TextRow(text: text, minX: sorted.map(\.minX).min() ?? 0, maxX: sorted.map(\.maxX).max() ?? 0,
                           midY: group.map(\.midY).reduce(0, +) / Double(group.count))
        }
    }
}
