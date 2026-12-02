//
//  FeeParser.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Finds service charge, tax, delivery, discount and a stated total in the chat with regular expressions.
nonisolated enum FeeParser {
    nonisolated struct Result: Hashable, Sendable {
        var fees: FeeSettings
        var statedTotal: Int?
        /// Line numbers that set a fee or a total.
        var feeLines: Set<Int>
    }

    static func parse(_ lines: [ChatLine]) -> Result {
        var fees = FeeSettings()
        var foundService = false, foundTax = false, foundDelivery = false, foundDiscount = false
        var statedTotal: Int?
        var feeLines: Set<Int> = []

        for line in lines {
            let text = line.text.lowercased()
            if !foundService, let match = text.firstMatch(of: #/(?:service|servis)(?:\s*charge)?\s*:?\s*(\d+(?:[.,]\d+)?)\s*%/#),
               let percent = percentValue(match.1) {
                fees.servicePercent = percent
                foundService = true
                feeLines.insert(line.number)
            }
            if !foundTax, let match = text.firstMatch(of: #/(?:pajak|tax|pb1|ppn)\s*:?\s*(\d+(?:[.,]\d+)?)\s*%/#),
               let percent = percentValue(match.1) {
                fees.taxPercent = percent
                foundTax = true
                feeLines.insert(line.number)
            }
            if !foundDelivery,
               let match = text.firstMatch(of: #/(?:ongkir|ongkos kirim|delivery)\s*:?\s*((?:rp\s*)?\d[\d.,]*\s*(?:rb|ribu|k|jt)?)/#),
               let amount = RupiahParser.parse(String(match.1)) {
                fees.delivery = amount
                foundDelivery = true
                feeLines.insert(line.number)
            }
            if !foundDiscount, let match = text.firstMatch(of: #/(?:diskon|discount|promo|potongan)\s*:?\s*(\d+(?:[.,]\d+)?)\s*%/#),
               let percent = percentValue(match.1) {
                fees.discountKind = .percent
                fees.discountValue = percent
                foundDiscount = true
                feeLines.insert(line.number)
            }
            if !foundDiscount,
               let match = text.firstMatch(of: #/(?:diskon|discount|promo|potongan)\s*:?\s*((?:rp\s*)?\d[\d.,]*\s*(?:rb|ribu|k|jt)?)/#),
               let amount = RupiahParser.parse(String(match.1)) {
                fees.discountKind = .amount
                fees.discountValue = Double(amount)
                foundDiscount = true
                feeLines.insert(line.number)
            }
            if statedTotal == nil, let match = text.firstMatch(of: #/\btotal\s*:?\s*((?:rp\s*)?\d[\d.,]*\s*(?:rb|ribu|k|jt)?)/#),
               let amount = RupiahParser.parse(String(match.1)) {
                statedTotal = amount
                feeLines.insert(line.number)
            }
        }
        return Result(fees: fees, statedTotal: statedTotal, feeLines: feeLines)
    }

    private static func percentValue(_ text: Substring) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: "."))
    }
}
