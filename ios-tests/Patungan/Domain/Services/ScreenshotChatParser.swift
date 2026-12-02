//
//  ScreenshotChatParser.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import Foundation

/// Turns a chat screenshot (WhatsApp and apps laid out like it) into "Name: message" lines.
///
/// The layout carries what the text alone can't:
/// - Rows against the left edge are other people's bubbles; rows against the right edge are the user's own, sent as "Aku".
/// - A bubble ends at its time ("12.31", "12:31 PM"), which is removed with any read ticks, however the ticks were read ("✓✓", "J/", "MI").
/// - In a group, a short capitalised row at the start of a left bubble is the sender's name; later bubbles without a name belong to the same sender.
/// - In a one-to-one chat no bubble has a name, so every left bubble belongs to the name in the chat's header, or "Teman" when there is no header.
/// - Rows indented inside a left bubble are a quoted reply, so they are skipped rather than counted twice.
/// - The header, centred rows, "Forwarded" labels, call bubbles, the status bar, avatars and the wallpaper's doodles are skipped.
/// - Inside a bubble, a row without a price or a row that fills the bubble's width runs on into the next row, because a long message wraps.
nonisolated enum ScreenshotChatParser {
    /// The sender name for the user's own messages.
    static let myName = "Aku"
    /// The other person in a one-to-one chat, when the header's name can't be read.
    static let otherName = "Teman"

    private enum Side {
        case incoming
        case outgoing
    }

    /// One row inside a bubble, with its width, which tells a wrapped line from a short one.
    struct BubbleRow: Hashable, Sendable {
        var text: String
        var width: Double
    }

    private struct Bubble {
        var side: Side
        /// The sender's name when the bubble shows one, which only happens in a group.
        var name: String?
        var rows: [BubbleRow] = []
    }

    /// Words that start a message, so a row made of them is never a sender's name.
    static let notNames: Set<String> = OrderResolver.pronouns.union(RuleBasedChatReader.fillerWords).union([
        "ok", "oke", "okay", "siap", "iya", "ya", "yaa", "halo", "hai", "hi", "guys", "gais", "btw", "nah", "jadi",
        "makasih", "thanks", "tolong", "pagi", "siang", "sore", "malam", "mantap", "sip", "wkwk", "noted",
        "fyi", "info", "update", "reminder", "pengumuman", "all", "forwarded", "diteruskan",
    ])

    // MARK: - Detecting a chat

    /// True when many rows end in a message time, which receipts almost never do.
    static func looksLikeChat(_ rows: [TextRow]) -> Bool {
        let body = rows.filter { $0.midY < statusBarTop }
        let timed = body.filter { stripTime($0.text).endsBubble }.count
        return timed >= 2 && timed * 4 >= body.count
    }

    // MARK: - Reading the chat

    static func chatLines(from texts: [RecognizedText]) -> [String] {
        // Wallpaper doodles are read as stray numbers and letters; dropping them first keeps them out of the rows and the edges.
        var kept = texts.filter { isMessageText($0.text) }
        guard let leftEdge = findLeftEdge(of: messageRows(of: kept)) else { return [] }
        // A doodle left of every bubble would join a bubble's row and drag its edge, so it goes before the rows are built again.
        kept.removeAll { $0.minX < leftEdge - 0.02 }
        let body = messageRows(of: kept)
        let timedRows = body.filter { stripTime($0.text).endsBubble }
        guard let rightEdge = (timedRows.isEmpty ? body : timedRows).map(\.maxX).max() else { return [] }

        func side(of row: TextRow) -> Side? {
            if row.minX <= leftEdge + 0.06 { return .incoming }
            if row.maxX >= rightEdge - 0.06 && row.minX > leftEdge + 0.15 { return .outgoing }
            return nil
        }

        var bubbles: [Bubble] = []
        var current: Bubble?
        var knownNames: [String] = []
        var contactNames: [String: String] = [:]

        func endBubble() {
            if let bubble = current, bubble.name != nil || !bubble.rows.isEmpty {
                bubbles.append(bubble)
            }
            current = nil
        }

        // The header (the chat's name, and a group's member list) sits above the first bubble.
        // It ends at the first left bubble or the first time, whichever comes first.
        let headerCount = body.prefix { row in
            row.midY >= headerBottom && side(of: row) != .incoming && !stripTime(row.text).endsBubble
        }.count

        for (index, row) in body.enumerated() where index >= headerCount {
            guard let rowSide = side(of: row) else {
                // A centred row, such as a header or a time on its own line, sits between bubbles.
                endBubble()
                continue
            }
            if rowSide == .incoming && row.minX > leftEdge + 0.02 {
                // An indented row inside a left bubble is a quoted reply.
                continue
            }
            if let bubble = current, bubble.side != rowSide {
                endBubble()
            }
            let (text, endsBubble) = stripTime(row.text)

            if rowSide == .incoming && current == nil && !endsBubble && index + 1 < body.count
                && side(of: body[index + 1]) == .incoming,
               let name = senderName(text, known: knownNames, contacts: &contactNames) {
                if !knownNames.contains(name) { knownNames.append(name) }
                current = Bubble(side: .incoming, name: name)
                continue
            }

            if current == nil {
                current = Bubble(side: rowSide)
            }
            if !text.isEmpty {
                current?.rows.append(BubbleRow(text: text, width: row.maxX - row.minX))
            }
            if endsBubble {
                endBubble()
            }
        }
        endBubble()

        // A group shows names in its bubbles; a one-to-one chat never does.
        let isGroup = bubbles.contains { $0.name != nil }
        let partner = isGroup ? nil : (headerName(in: Array(body.prefix(headerCount))) ?? otherName)
        var lastSender: String?
        var lines: [String] = []
        for bubble in bubbles {
            let sender: String?
            switch bubble.side {
            case .outgoing:
                sender = myName
            case .incoming:
                if let name = bubble.name { lastSender = name }
                sender = bubble.name ?? (isGroup ? lastSender : partner)
            }
            for text in joinWrappedRows(bubble.rows) where letterCount(text) >= 2 {
                if let sender {
                    lines.append("\(sender): \(text)")
                } else {
                    // Without a known sender the line stays sender-less, so its items wait under Not claimed yet.
                    lines.append(text.replacingOccurrences(of: ":", with: " "))
                }
            }
        }
        return lines
    }

    /// Adds a screenshot's lines to the end of the chat.
    /// Lines the chat already ends with are skipped, so overlapping screenshots of a long chat don't repeat messages.
    static func append(_ lines: [String], to chat: String) -> String {
        let trimmed = chat.trimmingCharacters(in: .whitespacesAndNewlines)
        let existing = trimmed.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        var overlap = 0
        for count in stride(from: min(existing.count, lines.count), through: 1, by: -1)
        where Array(existing.suffix(count)) == Array(lines.prefix(count)) {
            overlap = count
            break
        }
        let new = lines.dropFirst(overlap)
        guard !new.isEmpty else { return chat }
        guard !trimmed.isEmpty else { return new.joined(separator: "\n") }
        // A receipt block alone keeps its blank line after it, so a later scan can still replace it.
        let isOnlyReceipt = trimmed.hasPrefix(ReceiptParser.header + "\n") && !trimmed.contains("\n\n")
        return trimmed + (isOnlyReceipt ? "\n\n" : "\n") + new.joined(separator: "\n")
    }

    // MARK: - Helpers

    /// Rows above this line are the phone's status bar.
    private static let statusBarTop = 0.95
    /// Rows above this line can be the chat's header.
    private static let headerBottom = 0.82
    /// A row at least this wide (of the screen's width) has probably wrapped onto the next row.
    private static let wrapWidth = 0.55

    /// Removes a message time from the start or end of a row, with any read ticks after it.
    /// Returns the rest of the text and whether a time was found, which ends the bubble.
    /// Ticks are often read as letters ("J/", "MI", "W"), and "20.02 ✓✓" can come back as "2002MI", so a time without its dot counts when ticks follow it.
    static func stripTime(_ text: String) -> (text: String, endsBubble: Bool) {
        var rest = text
        var found = false
        let trailing = #/\s*\b(?:(?:[01]?\d|2[0-3])[.:][0-5]\d(?![\d.,])(?:\s?[AaPp]\.?[Mm]\.?)?(?:\s*[^\sA-Za-z0-9]{1,3}|\s*[JVWMIl|\/\\√✓✔]{1,3})?|(?:[01]?\d|2[0-3])[0-5]\d(?:\s*[^\sA-Za-z0-9]{1,3}|\s*[JVWMIl|\/\\√✓✔]{1,3}))\s*$/#
        if let match = rest.firstMatch(of: trailing) {
            rest.removeSubrange(match.range)
            found = true
        }
        let leading = #/^\s*(?:(?:read|dibaca)\s+)?(?:[01]?\d|2[0-3])[.:][0-5]\d(?![\d.,])(?:\s?[AaPp]\.?[Mm]\.?)?\s*/#.ignoresCase()
        if let match = rest.firstMatch(of: leading) {
            rest.removeSubrange(match.range)
            found = true
        }
        if found {
            rest = rest.replacing(#/\s*\b(?:diedit|edited)\s*$/#.ignoresCase(), with: "")
        }
        return (rest.trimmingCharacters(in: .whitespaces), found)
    }

    /// The sender's name if the row looks like one: one to three capitalised words, or an unsaved contact's row.
    /// An unsaved contact shows "~ Name" with the phone number beside it, which is a sure sign, so that name is taken as written.
    /// A phone number with no name becomes "Kontak A", "Kontak B" and so on, because a chat line's sender is letters only.
    static func senderName(_ text: String, known: [String], contacts: inout [String: String]) -> String? {
        var candidate = text.trimmingCharacters(in: .whitespaces)
        // The phone number sits at one end of the row (after the name on iPhone, before it on Android); OCR sometimes drops its "+".
        if let phone = candidate.firstMatch(of: #/^\s*\+?\d[\d\s\-()]{8,}\d|\+?\d[\d\s\-()]{8,}\d\s*$/#) {
            let number = String(candidate[phone.range])
            candidate.removeSubrange(phone.range)
            candidate = candidate.trimmingCharacters(in: CharacterSet(charactersIn: " ~-–—·"))
            if candidate.filter(\.isLetter).isEmpty {
                return number.hasPrefix("+") ? contactName(for: number.filter(\.isNumber), contacts: &contacts) : nil
            }
            guard candidate.split(separator: " ").count <= 3 else { return nil }
            return cleanName(candidate)
        }
        if candidate.hasPrefix("~") {
            return cleanName(String(candidate.dropFirst()))
        }

        let folded = candidate.folding(options: .diacriticInsensitive, locale: nil)
            .filter { ($0.isASCII && $0.isLetter) || $0 == " " || $0 == "'" || $0 == "." }
        let words = folded.split(separator: " ").map(String.init)
        guard (1...3).contains(words.count) else { return nil }
        let name = words.joined(separator: " ")
        if let match = known.first(where: { $0.lowercased() == name.lowercased() }) {
            return match
        }
        // The row must be the whole name: nothing was dropped except accents and emoji.
        guard candidate.filter(\.isNumber).isEmpty else { return nil }
        for word in words {
            guard let first = word.first, first.isUppercase, !notNames.contains(word.lowercased()) else { return nil }
        }
        return name
    }

    private static func contactName(for digits: String, contacts: inout [String: String]) -> String {
        if let name = contacts[digits] { return name }
        let letter = Character(UnicodeScalar(UInt8(65 + contacts.count % 26)))
        let name = "Kontak \(letter)"
        contacts[digits] = name
        return name
    }

    /// Joins a wrapped message back together.
    /// A row runs on into the next when it has no price, or when it is wide enough to have wrapped; a short row with a price is a whole order line.
    static func joinWrappedRows(_ rows: [BubbleRow]) -> [String] {
        var lines: [String] = []
        var pending = ""
        for row in rows {
            pending = pending.isEmpty ? row.text : pending + " " + row.text
            if RupiahParser.parse(row.text) != nil && row.width < wrapWidth {
                lines.append(pending)
                pending = ""
            }
        }
        if !pending.isEmpty {
            lines.append(pending)
        }
        return lines
    }

    /// The rows below the status bar, without dates, call bubbles and other rows that are never messages.
    private static func messageRows(of texts: [RecognizedText]) -> [TextRow] {
        TextRow.rows(from: texts).filter { $0.midY < statusBarTop && !isNoise($0.text) }
    }

    /// Where left bubbles start. A doodle read as a word sits alone, so only edges that end a message with its time, or that two rows share, count.
    private static func findLeftEdge(of body: [TextRow]) -> Double? {
        let textRows = body.filter { letterCount($0.text) >= 3 }
        let timed = textRows.filter { stripTime($0.text).endsBubble }.map(\.minX)
        let starts = textRows.map(\.minX).sorted()
        let shared = starts.indices.dropLast().filter { starts[$0 + 1] - starts[$0] <= 0.01 }.map { starts[$0] }
        return (timed + shared).min() ?? starts.first
    }

    /// The name in a one-to-one chat's header, such as "Mami": the first header row that can be a name.
    private static func headerName(in header: [TextRow]) -> String? {
        for row in header where row.text.filter(\.isNumber).isEmpty {
            if let name = cleanName(row.text), !notNames.contains(name.lowercased()) {
                return name
            }
        }
        return nil
    }

    /// Makes a name a chat line can carry: letters only, at most three words, starting with a capital.
    /// Returns nil when nothing usable is left, e.g. for "❤️".
    static func cleanName(_ text: String) -> String? {
        let folded = text.folding(options: .diacriticInsensitive, locale: nil)
            .map { ($0.isASCII && $0.isLetter) || $0 == "'" || $0 == "." ? $0 : " " }
        let words = String(folded).split(separator: " ")
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "'.")) }
            .filter { !$0.isEmpty }
            .prefix(3)
        guard let first = words.first, first.first?.isLetter == true else { return nil }
        let name = words.joined(separator: " ")
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    /// Text worth keeping from a chat screenshot: words, a time or a price, but not a doodle read as "24" or "m".
    private static func isMessageText(_ text: String) -> Bool {
        letterCount(text) >= 2 || stripTime(text).endsBubble || RupiahParser.parse(text) != nil
    }

    private static func letterCount(_ text: String) -> Int {
        text.filter(\.isLetter).count
    }

    private static func isNoise(_ text: String) -> Bool {
        let lower = text.lowercased().trimmingCharacters(in: .whitespaces)
        let wholeRow: Set<String> = ["hari ini", "kemarin", "today", "yesterday", "online", "typing...", "mengetik...",
                                     "mengetik", "typing", "forwarded", "diteruskan", "forwarded many times",
                                     "diteruskan berkali-kali"]
        if wholeRow.contains(lower) { return true }
        if lower.firstMatch(of: #/^\d+\s*(?:sec|secs|min|mins|detik|menit)\b/#) != nil {
            // The length of a call, e.g. "7 sec 20.13".
            return true
        }
        return lower.firstMatch(of: #/ketik pesan|type a message|terenkripsi|end-to-end|encrypted|terakhir dilihat|last seen|ketuk di sini|tap here|pesan ini (?:telah )?dihapus|this message was deleted|voice call|video call|panggilan suara|panggilan video|panggilan tak terjawab|missed (?:voice |video )?call|no answer|tidak dijawab/#) != nil
    }
}
