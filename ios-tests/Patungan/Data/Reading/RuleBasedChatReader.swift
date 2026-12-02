//
//  RuleBasedChatReader.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// The last resort when no model can read the chat: one set of regular expressions per line.
/// It handles tidy orders ("Budi: es teh 2x 8rb", "aku bakso 20rb", "ga jadi sate", "ga jdi kerupuk") and returns the same reading shape as the models.
nonisolated struct RuleBasedChatReader: ChatReader {
    func read(_ lines: [ChatLine]) async throws -> ReaderResult {
        let started = ContinuousClock.now
        let reading = ChatReading(lines: lines.map(Self.readLine))
        return ReaderResult(reading: reading, source: .rules, duration: ContinuousClock.now - started)
    }

    /// Words that are never part of an item's name.
    static let fillerWords: Set<String> = [
        "aku", "saya", "gue", "gw", "pesen", "pesan", "mau", "tambah", "aja", "ya", "dong", "deh", "eh", "juga",
        "sama", "yang", "ganti", "order", "nitip", "pake", "pakai", "plus", "dan", "terus", "trus", "total", "x",
    ]

    static func readLine(_ line: ChatLine) -> LineReading {
        if !FeeParser.parse([line]).feeLines.isEmpty {
            return .empty(line: line.number)
        }
        var text = line.text.lowercased()

        var cancels: [String] = []
        if let cancel = OrderResolver.cancellation(in: text) {
            if !cancel.target.isEmpty {
                cancels.append(cancel.target)
            }
            text = text.replacingCharacters(in: cancel.range, with: " ")
        }

        var sameAs: String?
        if let match = line.text.firstMatch(of: #/(?:samain|sama|same as|kayak|kaya)\s+(?:kayak\s+|kaya\s+|sama\s+)?([A-Za-z]+)/#.ignoresCase()) {
            let name = String(match.1)
            if !fillerWords.contains(name.lowercased()) && !OrderResolver.pronouns.contains(name.lowercased()) {
                sameAs = name
            }
        }

        let isQuestion = text.contains("?")
        let startsWithPronoun = text.firstMatch(of: #/^\s*(?:aku|saya|gue|gw)\b/#) != nil
        var items: [ItemReading] = []
        for rawSegment in text.split(whereSeparator: { $0 == "," || $0 == "+" }) {
            for segment in String(rawSegment).components(separatedBy: " dan ") {
                if let item = readItem(String(segment), allowUnpriced: startsWithPronoun && !isQuestion) {
                    items.append(item)
                }
            }
        }
        if sameAs != nil {
            items.removeAll { $0.priceText == nil }
        }
        return LineReading(line: line.number, items: items, cancels: cancels, sameAs: sameAs)
    }

    private static func readItem(_ segment: String, allowUnpriced: Bool) -> ItemReading? {
        var rest = segment
        var priceText: String?
        if let match = rest.firstMatch(of: #/@?\s*(?:rp\s*)?\d+(?:[.,]\d+)?\s*(?:rb|ribu|k|jt)\b|@?\s*(?:rp\s*)?\d{1,3}(?:\.\d{3})+(?:,-)?|\bgoceng\b|\bceban\b/#) {
            priceText = String(match.0).trimmingCharacters(in: .whitespaces)
            rest = rest.replacingCharacters(in: match.range, with: " ")
        }
        guard priceText != nil || allowUnpriced else { return nil }

        var forNames: [String] = []
        if let match = rest.firstMatch(of: #/\b(?:buat|untuk)\s+([a-z]+)/#) {
            let name = String(match.1)
            if !OrderResolver.pronouns.contains(name) && !OrderResolver.groupWords.contains(name) {
                forNames.append(name.prefix(1).uppercased() + name.dropFirst())
            }
            rest = rest.replacingCharacters(in: match.range, with: " ")
        }

        var quantity = 1
        if let match = rest.firstMatch(of: #/(\d+)\s*x\b|\bx\s*(\d+)/#) {
            quantity = Int(match.1 ?? match.2 ?? "1") ?? 1
            rest = rest.replacingCharacters(in: match.range, with: " ")
        } else if let match = rest.firstMatch(of: #/\b(\d{1,2})\b/#) {
            quantity = Int(match.1) ?? 1
            rest = rest.replacingCharacters(in: match.range, with: " ")
        }

        let words = rest.split(whereSeparator: { !$0.isLetter }).map(String.init)
            .filter { !fillerWords.contains($0) && !OrderResolver.groupWords.contains($0) }
        let name = words.joined(separator: " ")
        guard !name.isEmpty, !OrderResolver.isFeeName(name) else { return nil }
        return ItemReading(name: name, quantity: max(1, quantity), priceText: priceText,
                           priceIsForAllUnits: segment.contains("total"), forNames: forNames)
    }
}
