//
//  SummaryFormatter.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// The chat-ready summary: one line per person, to paste back into the group.
nonisolated enum SummaryFormatter {
    /// The optional title goes first, e.g. "Makan siang".
    /// Items nobody claimed yet get their own line, so the group sees what isn't in anyone's share.
    static func text(for split: SplitResult, title: String? = nil, unclaimedTotal: Int = 0) -> String {
        var lines: [String] = []
        if let title, !title.isEmpty {
            lines.append(title)
        }
        lines += split.shares.map { "\($0.person): \(RupiahFormatter.string($0.total))" }
        if unclaimedTotal > 0 {
            lines.append("Not claimed yet: \(RupiahFormatter.string(unclaimedTotal))")
        }
        lines.append("")
        lines.append("Total: \(RupiahFormatter.string(split.total))")
        return lines.joined(separator: "\n")
    }
}
