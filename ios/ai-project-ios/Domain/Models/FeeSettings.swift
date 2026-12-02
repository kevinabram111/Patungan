//
//  FeeSettings.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Service charge, tax, delivery and discount for the whole bill.
nonisolated struct FeeSettings: Hashable, Sendable {
    nonisolated enum DiscountKind: String, CaseIterable, Hashable, Sendable {
        case off
        case amount
        case percent
    }

    var servicePercent: Double = 0
    /// PB1 or other restaurant tax.
    var taxPercent: Double = 0
    /// When true, tax is charged on the subtotal plus the service charge, as most restaurants do.
    var taxOnService = true
    /// Shared equally by everyone on the bill.
    var delivery = 0
    var discountKind: DiscountKind = .off
    /// Rupiah for `.amount`, percent for `.percent`.
    var discountValue: Double = 0

    static let none = FeeSettings()

    var isEmpty: Bool {
        servicePercent == 0 && taxPercent == 0 && delivery == 0 && (discountKind == .off || discountValue == 0)
    }
}
