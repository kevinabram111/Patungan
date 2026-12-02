//
//  SampleExpectations.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// What the test kit's expected.json says each sample chat should come to.
nonisolated enum SampleExpectations {
    nonisolated struct Expectation: Sendable {
        var totals: [String: Int]
        var servicePercent: Double
        var taxPercent: Double
        var delivery: Int
        var discount: Int
        /// Prices the user types in for items the chat leaves unpriced, before the totals are checked.
        var enteredPrices: [String: Int] = [:]
    }

    static let byID: [String: Expectation] = [
        "core-01": Expectation(totals: ["Andi": 63525, "Budi": 53130, "Caca": 60060], servicePercent: 5, taxPercent: 10, delivery: 0, discount: 0),
        "core-02": Expectation(totals: ["Andi": 25000, "Budi": 21000, "Caca": 21000, "Dina": 35000], servicePercent: 0, taxPercent: 0, delivery: 12000, discount: 0),
        "core-03": Expectation(totals: ["Eko": 41000, "Fani": 27000, "Gilang": 30000], servicePercent: 0, taxPercent: 0, delivery: 0, discount: 0),
        "core-04": Expectation(totals: ["Hana": 36960, "Indra": 60060, "Joko": 8085], servicePercent: 5, taxPercent: 10, delivery: 0, discount: 0),
        "core-05": Expectation(totals: ["Kiki": 19224, "Lia": 21607, "Mira": 27169], servicePercent: 0, taxPercent: 0, delivery: 10000, discount: 15000, enteredPrices: ["martabak manis": 30000]),
        "edge-01": Expectation(totals: ["Nadia": 28000, "Omar": 24000, "Putri": 6000], servicePercent: 0, taxPercent: 0, delivery: 0, discount: 0),
        "edge-02": Expectation(totals: ["Rizky": 18000, "Sasa": 17000, "Tono": 17000], servicePercent: 0, taxPercent: 0, delivery: 0, discount: 0),
        "edge-03": Expectation(totals: ["Uli": 54450, "Vino": 60500, "Wulan": 38720], servicePercent: 10, taxPercent: 10, delivery: 0, discount: 0),
        "edge-04": Expectation(totals: ["Xena": 60000, "Yogi": 10000, "Zaki": 14000], servicePercent: 0, taxPercent: 0, delivery: 0, discount: 0),
        "edge-05": Expectation(totals: ["Adit": 32000, "Bella": 24000, "Citra": 37000, "Dimas": 27000, "Elsa": 22000, "Fajar": 34000, "Gita": 20000, "Hendra": 25000], servicePercent: 0, taxPercent: 0, delivery: 16000, discount: 0),
        "edge-06": Expectation(totals: ["Indah": 27000, "Joni": 55000], servicePercent: 0, taxPercent: 0, delivery: 0, discount: 0),
        "edge-07": Expectation(totals: [], servicePercent: 0, taxPercent: 0, delivery: 0, discount: 0),
        "edge-08": Expectation(totals: ["Nina": 20000, "Oki": 24000, "Pia": 10000], servicePercent: 0, taxPercent: 0, delivery: 0, discount: 0),
        "edge-09": Expectation(totals: ["Rani": 38115, "Sigit": 35805], servicePercent: 5, taxPercent: 10, delivery: 0, discount: 0),
        "edge-10": Expectation(totals: ["Tari": 405000, "Umar": 410000, "Vera": 400000], servicePercent: 0, taxPercent: 0, delivery: 0, discount: 0),
    ]
}
