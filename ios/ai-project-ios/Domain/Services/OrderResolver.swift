//
//  OrderResolver.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Turns line readings into a bill with the v3 rules, so every reader's output is checked the same way.
///
/// A reader only reports what each line orders, cancels or copies. These rules distrust anything a model can get wrong:
/// - An item counts only if its name appears in that line, and only if the line didn't cancel or copy it.
/// - A cancellation in chat shorthand that the reader missed ("ga jdi kerupuk") still removes the sender's item; one that matches nothing is flagged.
/// - A price counts only if it is written in that line; otherwise a line with one item takes the line's only price, then the same item's earlier price.
/// - A quantity above 1 counts only if the line shows it ("2x", "3", "dua").
/// - A copy counts only if the line names that person and has a copy word (samain, sama, kayak, juga).
/// - Pronouns and group words ("kita bertiga") are never names; group words share the item with everyone.
/// - "Tono ketoprak, Sasa juga" gives each named person their own item instead of one shared item.
/// - Receipt or menu items that no order claims stay on the bill with no owners, under Not claimed yet.
/// - A shared item's price with no "@" or "per" is for all units ("es teh 2 buat kita berdua 16k" is 16k in all).
nonisolated enum OrderResolver {
    static let numberWords: [String: Int] = ["satu": 1, "dua": 2, "tiga": 3, "empat": 4, "lima": 5,
                                             "enam": 6, "tujuh": 7, "delapan": 8, "sembilan": 9, "sepuluh": 10]
    static let pronouns: Set<String> = ["aku", "saya", "gue", "gw", "kita", "kami", "semua", "bareng"]
    static let groupWords: Set<String> = ["kita", "bertiga", "berdua", "berempat", "berlima", "bareng", "semua"]
    static let aliases: [String: String] = ["nasgor": "nasi goreng", "migor": "mie goreng", "esteh": "es teh"]
    static let copyCues = ["samain", "sama", "same", "kayak", "juga", "ikut"]

    private struct Draft {
        var name: String
        var owners: [String]
        var everyone: Bool
        var quantity: Int
        var unitPrice: Int?
        var lineTotal: Int?
        var sourceLine: Int
    }

    static func resolve(_ lines: [ChatLine], _ reading: ChatReading) -> Bill {
        let feeResult = FeeParser.parse(lines)
        var items: [Draft] = []
        var menu: [Draft] = []
        var groupSenders: [String] = []
        var statuses: [Int: LineStatus] = [:]
        let readings = Dictionary(reading.lines.map { ($0.line, $0) }, uniquingKeysWith: { first, _ in first })
        let senders = lines.compactMap(\.sender).filter { !ChatPreprocessor.isEveryone($0) }
        let nameStopWords = pronouns.union(groupWords).union(ChatPreprocessor.everyoneWords)

        func knownName(_ name: String) -> String? {
            senders.first { sameName($0, name) } ?? items.flatMap(\.owners).first { sameName($0, name) }
        }

        for line in lines {
            guard let reading = readings[line.number] else {
                statuses[line.number] = .unclear("Not read yet")
                continue
            }
            let lower = line.text.lowercased()
            let senderIsEveryone = ChatPreprocessor.isEveryone(line.sender)
            let sender = senderIsEveryone ? nil : line.sender
            let hasGroupWord = groupWords.contains { lower.contains($0) }
            var changedSomething = false
            var unpricedNames: [String] = []

            // Copies count only when the line names that person and has a copy word ("samain kayak Budi").
            var copied = reading.sameAs.flatMap(knownName)
            if let name = copied, !(lower.contains(name.lowercased()) && copyCues.contains(where: { lower.contains($0) })) {
                copied = nil
            }
            var copiedNames: [String] = []
            if let sender, let copied, !sameName(copied, sender) {
                let theirs = items.filter { !$0.everyone && $0.owners.count == 1 && sameName($0.owners[0], copied) }
                for var item in theirs {
                    item.owners = [sender]
                    item.sourceLine = line.number
                    items.append(item)
                    copiedNames.append(item.name)
                    changedSomething = true
                }
            }

            // Cancellations remove the sender's latest matching item.
            func isOwnItem(_ item: Draft) -> Bool {
                sender.map { name in item.owners.contains { sameName($0, name) } } ?? true
            }
            var removedCount = 0
            for cancelled in reading.cancels {
                if let index = items.lastIndex(where: { isOwnItem($0) && sameItem($0.name, cancelled) }) {
                    items.remove(at: index)
                    removedCount += 1
                }
            }
            // The reader can miss a cancellation in chat shorthand ("ga jdi kerupuk", "gk jd sate"), so the line is checked here too.
            // An item the reader already cancelled isn't removed twice.
            var cancelledNames = reading.cancels
            let cancelPhrase = cancellation(in: lower)
            if let cancelPhrase {
                var names: [String] = []
                for item in items.reversed() where isOwnItem(item) && nameInLine(item.name, cancelPhrase.target)
                    && !names.contains(where: { sameItem($0, item.name) })
                    && !cancelledNames.contains(where: { sameItem($0, item.name) }) {
                    names.append(item.name)
                }
                for name in names {
                    if let index = items.lastIndex(where: { isOwnItem($0) && sameItem($0.name, name) }) {
                        items.remove(at: index)
                        removedCount += 1
                    }
                }
                cancelledNames += names
            }
            if removedCount > 0 {
                changedSomething = true
            }
            // A cancellation that matched nothing ("ga jadi deh") is left for the user to check, not guessed.
            let missedCancellation = cancelPhrase != nil && removedCount == 0

            // Only items that really come from this line are kept.
            let pieces: [(reading: ItemReading, name: String)] = reading.items.compactMap { piece in
                let name = piece.name.trimmingCharacters(in: .whitespaces)
                if name.isEmpty || isFeeName(name) { return nil }
                if !nameInLine(name, line.text) { return nil }
                if cancelledNames.contains(where: { sameItem(name, $0) }) { return nil }
                if copiedNames.contains(where: { sameItem(name, $0) }) { return nil }
                return (piece, name)
            }

            var isMenuLine = false
            for (piece, startName) in pieces {
                var name = startName
                var quantity = max(1, piece.quantity)

                // The price counts only if it is really written in this line.
                var priceText = piece.priceText ?? ""
                if !priceText.isEmpty && !squash(line.text).contains(squash(priceText)) {
                    priceText = ""
                }
                var price = RupiahParser.parse(priceText)
                for slang in RupiahParser.slang where name.lowercased().contains(slang.word) {
                    price = price ?? slang.value
                    name = name.replacingOccurrences(of: slang.word, with: "", options: .caseInsensitive)
                        .trimmingCharacters(in: .whitespaces)
                }
                // A number word left at the end of the name is a quantity ("kerupuk dua").
                if let last = name.split(separator: " ").last, let number = numberWords[last.lowercased()], quantity == 1 {
                    quantity = number
                    name = name.split(separator: " ").dropLast().joined(separator: " ")
                }
                // A quantity above 1 counts only when the line shows it.
                if quantity > 1 && !quantityEvidence(line.text).contains(quantity) {
                    quantity = 1
                }
                // The line's only item takes the line's only price.
                if price == nil && pieces.count == 1 {
                    price = RupiahParser.parse(line.text)
                }

                // Per unit or for all units: explicit words win, and the reader's flag only breaks ties.
                let priceWords = (priceText + " " + lower).lowercased()
                let isTotal: Bool
                if priceWords.contains("total") {
                    isTotal = true
                } else if priceWords.contains("@") || priceWords.contains("seporsi") || priceWords.contains("per ")
                            || priceWords.firstMatch(of: #/\d\s*x|x\s*\d/#) != nil {
                    isTotal = false
                } else if hasGroupWord && quantity > 1 {
                    // "Es teh 2 buat kita berdua 16k" is what the group pays for both, not 16k each.
                    isTotal = true
                } else {
                    isTotal = piece.priceIsForAllUnits && quantity > 1
                }
                var unit = price.map { isTotal ? $0 / quantity : $0 }
                var total = price.map { isTotal ? $0 : $0 * quantity }

                // Owners are the names written in the line, minus pronouns and group words.
                var named = piece.forNames
                    .filter { name in !name.lowercased().split(separator: " ").contains { nameStopWords.contains(String($0)) } }
                    .map { knownName($0) ?? $0 }
                if hasGroupWord, let sender {
                    named.removeAll { sameName($0, sender) }
                }

                // A missing price reuses the same item's earlier price ("Sasa juga ketoprak", a receipt above).
                if unit == nil, let earlier = (items + menu).last(where: { sameItem($0.name, name) && $0.unitPrice != nil }) {
                    unit = earlier.unitPrice
                    total = earlier.unitPrice.map { $0 * quantity }
                }
                if total == nil {
                    unpricedNames.append(name)
                }

                let draft = Draft(name: name, owners: [], everyone: false, quantity: quantity,
                                  unitPrice: unit, lineTotal: total, sourceLine: line.number)
                if named.count > 1 && lower.contains("juga") {
                    // "Tono ketoprak, Sasa juga": one item each, not one shared item.
                    for person in named {
                        var own = draft
                        own.owners = [person]
                        items.append(own)
                    }
                } else if !named.isEmpty {
                    var shared = draft
                    shared.owners = named
                    if hasGroupWord, let sender, !shared.owners.contains(where: { sameName($0, sender) }) {
                        shared.owners.append(sender)
                    }
                    items.append(shared)
                } else if senderIsEveryone || hasGroupWord {
                    var shared = draft
                    shared.everyone = true
                    items.append(shared)
                    if let sender { groupSenders.append(sender) }
                } else if let sender {
                    var own = draft
                    own.owners = [sender]
                    items.append(own)
                } else {
                    menu.append(draft)
                    isMenuLine = true
                    continue
                }
                changedSomething = true
            }

            if let firstUnpriced = unpricedNames.first {
                statuses[line.number] = .unclear("No price for \(firstUnpriced)")
            } else if missedCancellation {
                statuses[line.number] = .unclear("Looks like a cancellation")
            } else if changedSomething {
                statuses[line.number] = .parsed
            } else if isMenuLine {
                statuses[line.number] = .menu
            } else if feeResult.feeLines.contains(line.number) {
                statuses[line.number] = .fee
            } else {
                statuses[line.number] = .ignored
            }
        }

        var people: [String] = []
        for name in items.flatMap(\.owners) + groupSenders where !people.contains(where: { sameName($0, name) }) {
            people.append(name)
        }
        var orderItems = items.map { draft in
            OrderItem(name: draft.name, owners: draft.everyone ? people : draft.owners, quantity: draft.quantity,
                      lineTotal: draft.lineTotal, sourceLine: draft.sourceLine)
        }
        orderItems += unclaimed(menu: menu, claimedBy: items)
        return Bill(people: people, items: orderItems, fees: feeResult.fees, lineStatuses: statuses,
                    statedTotal: feeResult.statedTotal)
    }

    /// Priced receipt or menu items that no order below them claimed, with the units still left.
    /// They stay on the bill with no owners, so a scanned receipt never loses a price; the split leaves them out until someone is ticked.
    private static func unclaimed(menu: [Draft], claimedBy items: [Draft]) -> [OrderItem] {
        var left = menu.map { $0.unitPrice == nil ? 0 : $0.quantity }
        for item in items {
            var wanted = item.quantity
            for index in menu.indices where wanted > 0 && left[index] > 0 {
                guard menu[index].sourceLine < item.sourceLine, sameItem(menu[index].name, item.name) else { continue }
                let taken = min(wanted, left[index])
                left[index] -= taken
                wanted -= taken
            }
        }
        return menu.indices.compactMap { index in
            guard left[index] > 0, let unit = menu[index].unitPrice else { return nil }
            return OrderItem(name: menu[index].name, owners: [], quantity: left[index], lineTotal: unit * left[index],
                             sourceLine: menu[index].sourceLine)
        }
    }

    // MARK: - Cancellations

    /// Finds a cancellation in a lowercased line, with chat shorthand: "ga jadi", "gk jd", "ga jdi", "gajadi", "ga usah", "batal", "cancel".
    /// The target is what follows, up to a comma, a full stop or "ganti" ("ga jadi sate, ganti soto" cancels "sate"); it can be empty ("ga jadi deh").
    static func cancellation(in text: String) -> (range: Range<String.Index>, target: String)? {
        let pattern = #/\b(?:(?:ga|gak|gk|g|ngga|nggak|enggak|engga|tidak|tdk)\s*(?:jadi|jd|jdi|usah)|gajadi|gajd|gausah|batal(?:in|kan)?|cancel)\b\s*([^,.!?\n]*?)(?=\s*(?:$|[,.!?\n]|\b(?:ganti|tapi|diganti|terus|trus)\b))/#
        guard let match = text.firstMatch(of: pattern) else { return nil }
        return (match.range, String(match.1).trimmingCharacters(in: .whitespaces))
    }

    // MARK: - Matching helpers

    static func isFeeName(_ name: String) -> Bool {
        name.lowercased().firstMatch(of: #/^(?:ongkir|ongkos kirim|delivery|service|servis|pajak|tax|pb1|ppn|diskon|discount|promo|potongan|subtotal|total)\b/#) != nil
    }

    static func normalized(_ name: String) -> String {
        let lower = name.lowercased().trimmingCharacters(in: .whitespaces)
        return aliases[lower] ?? lower
    }

    static func sameItem(_ a: String, _ b: String) -> Bool {
        let x = normalized(a), y = normalized(b)
        guard !x.isEmpty, !y.isEmpty else { return false }
        return x == y || x.contains(y) || y.contains(x)
    }

    static func sameName(_ a: String, _ b: String) -> Bool {
        a.lowercased() == b.lowercased()
    }

    /// The line with prices, "level 5" and "1 liter" removed, so the numbers left are quantities.
    static func stripPrices(_ text: String) -> String {
        var t = text.lowercased()
        t = t.replacing(#/@?\s*\d+(?:[.,]\d+)?\s*(?:rb|ribu|k|jt|juta)\b/#, with: " ")
        t = t.replacing(#/@?\s*\d{1,3}(?:\.\d{3})+(?:,-)?/#, with: " ")
        t = t.replacing(#/(?:level|lvl)\s*\d+/#, with: " ")
        t = t.replacing(#/\d+\s*(?:liter|ltr|ml)\b/#, with: " ")
        return t
    }

    /// The quantities a line actually shows, as digits or number words.
    static func quantityEvidence(_ text: String) -> Set<Int> {
        // A spice level ("ayam geprek level 3") is not a quantity.
        let t = stripPrices(text).replacing(#/(?i)\b(?:level|lvl|lv)\s*\d+/#, with: "")
        var found = Set(t.matches(of: #/\d+/#).compactMap { Int($0.0) })
        let words = t.split(whereSeparator: { !$0.isLetter }).map(String.init)
        for word in words {
            if let number = numberWords[word] { found.insert(number) }
        }
        return found
    }

    /// True when a word of the item's name (3 letters or more), or a known alias, appears in the line.
    static func nameInLine(_ name: String, _ text: String) -> Bool {
        let low = text.lowercased()
        let words = name.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 3 }
        if words.contains(where: { low.contains($0) }) { return true }
        return aliases.contains { low.contains($0.key) && $0.value == normalized(name) }
    }

    static func squash(_ text: String?) -> String {
        (text ?? "").lowercased().filter { !$0.isWhitespace }
    }
}
