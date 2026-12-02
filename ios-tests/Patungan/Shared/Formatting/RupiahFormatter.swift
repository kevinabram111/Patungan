//
//  RupiahFormatter.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Formats whole rupiah the Indonesian way, with dots between thousands: 63525 becomes "Rp63.525".
nonisolated enum RupiahFormatter {
    static func string(_ amount: Int) -> String {
        let digits = Array(String(abs(amount)))
        var grouped = ""
        for (index, digit) in digits.enumerated() {
            if index > 0 && (digits.count - index) % 3 == 0 {
                grouped.append(".")
            }
            grouped.append(digit)
        }
        return (amount < 0 ? "−Rp" : "Rp") + grouped
    }

    /// The amount, or "No price" when there is none.
    static func string(_ amount: Int?) -> String {
        amount.map { string($0) } ?? "No price"
    }
}
