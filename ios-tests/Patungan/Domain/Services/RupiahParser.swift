//
//  RupiahParser.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Turns prices as people write them into whole rupiah. The model never converts prices; this does.
nonisolated enum RupiahParser {
    static let slang: [(word: String, value: Int)] = [("goceng", 5_000), ("ceban", 10_000)]

    /// Returns 25000 for "25rb", 27000 for "Rp 27.000", 1200000 for "1,2jt" and 5000 for "goceng".
    /// Returns nil when the text is unclear, such as a bare "25".
    static func parse(_ text: String?) -> Int? {
        guard var t = text?.lowercased(), !t.isEmpty else { return nil }
        t = t.replacingOccurrences(of: "rp", with: "").replacingOccurrences(of: ",-", with: "")
        for entry in slang where t.contains(entry.word) {
            return entry.value
        }
        if let match = t.firstMatch(of: #/(\d+(?:[.,]\d+)?)\s*(?:jt|juta)/#),
           let number = Double(match.1.replacingOccurrences(of: ",", with: ".")) {
            return Int((number * 1_000_000).rounded())
        }
        if let match = t.firstMatch(of: #/(\d+(?:[.,]\d+)?)\s*(?:rb|ribu|k)\b/#),
           let number = Double(match.1.replacingOccurrences(of: ",", with: ".")) {
            return Int((number * 1_000).rounded())
        }
        if let match = t.firstMatch(of: #/\d{1,3}(?:\.\d{3})+/#) {
            return Int(match.0.replacingOccurrences(of: ".", with: ""))
        }
        if let match = t.firstMatch(of: #/\d+/#), let number = Int(match.0), number >= 1_000 {
            return number
        }
        return nil
    }
}
