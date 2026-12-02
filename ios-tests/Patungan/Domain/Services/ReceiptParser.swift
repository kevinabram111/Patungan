//
//  ReceiptParser.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import Foundation

/// What a receipt says: its items, its fees and its total.
nonisolated struct ScannedReceipt: Hashable, Sendable {
    nonisolated struct Item: Hashable, Sendable {
        var name: String
        var quantity: Int
        var unitPrice: Int
    }

    var items: [Item] = []
    var subtotal: Int?
    var discount: Int?
    var servicePercent: Double?
    var taxPercent: Double?
    var delivery: Int?
    var total: Int?

    var isEmpty: Bool { items.isEmpty }

    var itemsTotal: Int {
        items.reduce(0) { $0 + $1.unitPrice * $1.quantity }
    }
}

/// Turns the rows of a scanned receipt into chat lines that the readers and the resolver already understand.
///
/// The receipt becomes a block of sender-less lines at the top of the chat, the same shape as a receipt pasted into WhatsApp:
/// - Items become "Nasi goreng 25.000" or "Es jeruk 2x @8.000".
/// - Service and tax become percentages ("Service 5%", "PB1 10%"), worked out from the amounts when the receipt shows only amounts.
/// - Discount, delivery with any flat fees, and the total become "Diskon 15.000", "Ongkir 10.000" and "Total 176.715".
/// - Payment, change, dates, phone numbers, the cashier and other noise are skipped.
nonisolated enum ReceiptParser {
    /// The first line of a scanned block, so a second scan can replace the first.
    static let header = "Struk"

    // MARK: - Parsing

    /// Reads the rows of a receipt.
    static func parse(_ rows: [String]) -> ScannedReceipt {
        var receipt = ScannedReceipt()
        var serviceAmount: Int?
        var taxAmount: Int?
        var totals: [Int] = []
        var grandTotal: Int?
        // A name on a row without a price, such as "NASI GORENG SPESIAL" above "2 x 25.000 50.000".
        var pendingName: String?

        for rawRow in rows {
            let row = collapseSpaces(rawRow)
            let lower = row.lowercased()
            let parsed = splitRow(row)
            let label = parsed.label.lowercased()

            if isNoise(row: lower, label: label) {
                pendingName = nil
                continue
            }
            if label.firstMatch(of: #/^sub\s*-?\s*total/#) != nil {
                if let amount = parsed.amounts.last { receipt.subtotal = amount }
                pendingName = nil
                continue
            }
            if label.firstMatch(of: #/^(?:pembulatan|rounding)/#) != nil {
                pendingName = nil
                continue
            }
            if label.firstMatch(of: #/\b(?:grand\s*total|total|jumlah|tagihan|amount\s*due)\b/#) != nil {
                if let amount = parsed.amounts.last {
                    totals.append(amount)
                    if label.contains("grand") { grandTotal = amount }
                }
                pendingName = nil
                continue
            }
            if label.firstMatch(of: #/\b(?:service|servis|svc|s\.c|sc)\b/#) != nil {
                if let percent = percent(in: lower) {
                    receipt.servicePercent = percent
                } else {
                    serviceAmount = parsed.amounts.last
                }
                pendingName = nil
                continue
            }
            if label.firstMatch(of: #/\b(?:pb\s*1|pb1|pbjt|ppn|pajak|tax|vat)\b/#) != nil {
                if let percent = percent(in: lower) {
                    receipt.taxPercent = percent
                } else {
                    taxAmount = parsed.amounts.last
                }
                pendingName = nil
                continue
            }
            if label.firstMatch(of: #/^(?:diskon|discount|disc|promo|potongan|voucher)\b/#) != nil
                || (parsed.isNegative && !parsed.amounts.isEmpty) {
                if let amount = parsed.amounts.last { receipt.discount = (receipt.discount ?? 0) + amount }
                pendingName = nil
                continue
            }
            if label.firstMatch(of: #/\b(?:ongkir|ongkos\s*kirim|delivery|pengiriman|biaya|packaging|kemasan)\b/#) != nil {
                // Delivery and flat fees such as "Biaya layanan" are shared equally, so they add up into one delivery amount.
                if let amount = parsed.amounts.last { receipt.delivery = (receipt.delivery ?? 0) + amount }
                pendingName = nil
                continue
            }

            let letters = parsed.label.filter(\.isLetter).count
            if parsed.amounts.isEmpty {
                // A name without a price may belong to the next row.
                pendingName = letters >= 3 ? parsed.label : nil
                continue
            }
            let name: String
            if letters >= 3 {
                name = parsed.label
            } else if let pendingName {
                name = pendingName
            } else {
                continue
            }
            pendingName = nil
            if let item = makeItem(name: name, row: parsed) {
                receipt.items.append(item)
            }
        }

        receipt.total = grandTotal ?? totals.max()
        let base = (receipt.subtotal ?? receipt.itemsTotal) - (receipt.discount ?? 0)
        if receipt.servicePercent == nil, let serviceAmount, base > 0 {
            receipt.servicePercent = roundedPercent(Double(serviceAmount) / Double(base) * 100)
        }
        if receipt.taxPercent == nil, let taxAmount, base > 0 {
            let service = Double(base) * (receipt.servicePercent ?? 0) / 100
            receipt.taxPercent = roundedPercent(Double(taxAmount) / (Double(base) + service) * 100)
        }
        return receipt
    }

    // MARK: - Chat lines

    /// The receipt as chat lines, starting with the header.
    static func chatLines(for receipt: ScannedReceipt) -> [String] {
        var lines = [header]
        for item in receipt.items {
            if item.quantity > 1 {
                lines.append("\(item.name) \(item.quantity)x @\(dotted(item.unitPrice))")
            } else {
                lines.append("\(item.name) \(dotted(item.unitPrice))")
            }
        }
        if let subtotal = receipt.subtotal { lines.append("Subtotal \(dotted(subtotal))") }
        if let discount = receipt.discount, discount > 0 { lines.append("Diskon \(dotted(discount))") }
        if let service = receipt.servicePercent, service > 0 { lines.append("Service \(percentText(service))%") }
        if let tax = receipt.taxPercent, tax > 0 { lines.append("PB1 \(percentText(tax))%") }
        if let delivery = receipt.delivery, delivery > 0 { lines.append("Ongkir \(dotted(delivery))") }
        if let total = receipt.total { lines.append("Total \(dotted(total))") }
        return lines
    }

    /// Puts the receipt at the top of the chat, so the orders below can claim its items and reuse its prices.
    /// A block from an earlier scan is replaced rather than repeated.
    static func insert(_ receipt: ScannedReceipt, into chat: String) -> String {
        var rest = chat
        if rest.hasPrefix(header + "\n") {
            if let gap = rest.range(of: "\n\n") {
                rest = String(rest[gap.upperBound...])
            } else {
                rest = ""
            }
        }
        let block = chatLines(for: receipt).joined(separator: "\n")
        let others = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        return others.isEmpty ? block : block + "\n\n" + others
    }

    // MARK: - Row pieces

    private struct RowParts {
        /// The row without its amounts and quantities, e.g. "Es jeruk".
        var label: String
        /// Money amounts, left to right.
        var amounts: [Int]
        /// True when an amount is written per unit ("@8.000").
        var hasUnitMark: Bool
        var quantity: Int?
        /// True when an amount is shown as negative ("-15.000" or "(15.000)").
        var isNegative: Bool
    }

    private static func splitRow(_ row: String) -> RowParts {
        var labelWords: [String] = []
        var amounts: [Int] = []
        var hasUnitMark = false
        var quantity: Int?
        var isNegative = false
        // True right after "x" or "@", so "2 x 8.000" and "2 @ 8.000" read 8.000 as the price each.
        var unitMarkPending = false

        for rawToken in row.split(separator: " ").map(String.init) {
            var token = rawToken.lowercased()
            let isUnit = token.hasPrefix("@") || unitMarkPending
            unitMarkPending = false
            token = token.trimmingCharacters(in: CharacterSet(charactersIn: "@:*"))
            if token == "x" || token == "×" || rawToken == "@" {
                unitMarkPending = true
                continue
            }
            if token == "rp" || token == "rp." || token.isEmpty {
                unitMarkPending = isUnit
                continue
            }
            if let match = token.firstMatch(of: #/^(\d{1,2})[x×]([\d.,]+)$/#),
               let number = Int(match.1), let each = amount(String(match.2)) {
                // "2x8.000" written as one word.
                quantity = number
                amounts.append(each)
                hasUnitMark = true
                continue
            }
            var money = token
            if money.hasPrefix("rp.") { money.removeFirst(3) } else if money.hasPrefix("rp") { money.removeFirst(2) }
            if money.hasSuffix(",-") { money.removeLast(2) }
            let negative = money.hasPrefix("-") || money.hasPrefix("(")
            money = money.trimmingCharacters(in: CharacterSet(charactersIn: "-()"))
            if let amount = amount(money) {
                amounts.append(amount)
                hasUnitMark = hasUnitMark || (isUnit && amounts.count == 1)
                isNegative = isNegative || negative
                continue
            }
            if let match = token.firstMatch(of: #/^(\d{1,2})[x×]$|^[x×](\d{1,2})$/#),
               let number = Int(match.1 ?? match.2 ?? "") {
                quantity = number
                unitMarkPending = token.hasSuffix("x") || token.hasSuffix("×")
                continue
            }
            if token.firstMatch(of: #/^\d{1,2}$/#) != nil, amounts.isEmpty, let number = Int(token), number > 0 {
                // A small number before the price is the quantity column ("2 Es teh 10.000" or "Es teh 2 10.000").
                quantity = quantity ?? number
                continue
            }
            if token.firstMatch(of: #/^\d+$/#) != nil {
                // Item codes and other bare numbers aren't part of the name.
                continue
            }
            labelWords.append(rawToken.trimmingCharacters(in: CharacterSet(charactersIn: "@:*")))
        }

        let label = labelWords.joined(separator: " ")
            .replacingOccurrences(of: ":", with: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " -.,*#"))
        return RowParts(label: collapseSpaces(label), amounts: amounts, hasUnitMark: hasUnitMark,
                        quantity: quantity, isNegative: isNegative)
    }

    private static func makeItem(name: String, row: RowParts) -> ScannedReceipt.Item? {
        guard let last = row.amounts.last, last > 0 else { return nil }
        var quantity = max(1, row.quantity ?? 1)
        let unit: Int
        if row.amounts.count >= 2 {
            // Two amounts are the price each, then the line total.
            let each = row.amounts[row.amounts.count - 2]
            if row.quantity == nil, each > 0, last % each == 0, last / each > 1 {
                quantity = last / each
            }
            unit = last / quantity
        } else if row.hasUnitMark {
            unit = last
        } else if last % quantity == 0 {
            // One amount is the line total, the receipt's right-hand column.
            unit = last / quantity
        } else {
            // A total that doesn't divide by the number was never a quantity ("Mie level 3 25.000").
            quantity = 1
            unit = last
        }
        guard unit > 0 else { return nil }
        return ScannedReceipt.Item(name: displayName(name), quantity: quantity, unitPrice: unit)
    }

    // MARK: - Helpers

    /// Returns 25000 for "25.000", "25,000", "25.000,00" and "25000"; nil for anything that isn't money.
    static func amount(_ token: String) -> Int? {
        if token.firstMatch(of: #/^\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?$/#) != nil {
            var digits = token
            if digits.firstMatch(of: #/[.,]\d{2}$/#) != nil {
                digits.removeLast(3)
            }
            return Int(digits.filter(\.isNumber))
        }
        if token.firstMatch(of: #/^\d{4,7}$/#) != nil {
            return Int(token)
        }
        return nil
    }

    private static func isNoise(row: String, label: String) -> Bool {
        if row.firstMatch(of: #/\d{1,2}[\/\-.]\d{1,2}[\/\-.]\d{2,4}|\b\d{1,2}:\d{2}\b|\d{8,}/#) != nil {
            return true
        }
        let noise = #/\b(?:tunai|cash|kembali|kembalian|change|bayar|dibayar|payment|paid|debit|kredit|credit|card|kartu|qris|ovo|gopay|shopeepay|edc|kasir|cashier|meja|table|pax|guest|tamu|npwp|telp|tel|phone|struk|receipt|invoice|order\s*#|bill\s*no|tanggal|date|jam|time|terima\s*kasih|thank|wifi|password|instagram|www|http|alamat|jl|jalan|qty|item\s*count)\b/#
        return label.firstMatch(of: noise) != nil
    }

    private static func percent(in text: String) -> Double? {
        guard let match = text.firstMatch(of: #/(\d+(?:[.,]\d+)?)\s*%/#) else { return nil }
        return Double(match.1.replacingOccurrences(of: ",", with: "."))
    }

    /// Rounds to one decimal place, and to a whole number when it is that close, so 9.98 becomes 10.
    private static func roundedPercent(_ value: Double) -> Double {
        let whole = value.rounded()
        if abs(value - whole) < 0.1 { return whole }
        return (value * 10).rounded() / 10
    }

    private static func percentText(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }

    /// "NASI GORENG" becomes "Nasi goreng"; a name in mixed case is kept as written.
    static func displayName(_ name: String) -> String {
        let letters = name.filter(\.isLetter)
        guard !letters.isEmpty, letters.allSatisfy(\.isUppercase) else { return name }
        let lower = name.lowercased()
        return lower.prefix(1).uppercased() + lower.dropFirst()
    }

    /// Returns "25.000" for 25000.
    static func dotted(_ amount: Int) -> String {
        let digits = String(abs(amount))
        var grouped = ""
        for (index, digit) in digits.enumerated() {
            if index > 0 && (digits.count - index) % 3 == 0 {
                grouped.append(".")
            }
            grouped.append(digit)
        }
        return grouped
    }

    private static func collapseSpaces(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
