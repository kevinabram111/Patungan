//
//  DesignTokens.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Patungan's design tokens: the only colours, spacing, corner radii and type styles the views use.
/// The rules, borrowed from Uber Base, Airbnb DLS and Gojek Asphalt:
/// - Neutral greys carry the structure; colour always means something.
/// - Pandan green is for the main actions only; orange is only for "needs a look".
/// - Person colours appear in three places only: the avatar, the share bar and the chat bubble.
/// - One spacing scale, one card radius, capsules for every chip, and no one-off values in the views.
enum DS {
    /// Spacing on a 4-point grid.
    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let s: CGFloat = 12
        static let m: CGFloat = 16
        static let l: CGFloat = 24
    }

    enum Radius {
        static let card: CGFloat = 20
        static let bubble: CGFloat = 18
        static let bubbleTail: CGFloat = 6
    }

    enum Colors {
        /// The brand colour, for main actions and the app's tint.
        static let brand = Color.patungan
        /// The one warning colour: items without a price, unclear lines, a fallback reader.
        static let attention = Color.orange
        /// Behind chips and the chat editor.
        static let fill = Color.secondary.opacity(0.12)
        #if canImport(UIKit)
        /// Behind the cards of a shared image, the same grey as a grouped list.
        static let groupedBackground = Color(uiColor: .systemGroupedBackground)
        /// A card on the grouped background, the same as a grouped list's rows.
        static let card = Color(uiColor: .secondarySystemGroupedBackground)
        #endif
        /// How strongly a person's colour tints their bubble or selected row.
        static let personTint = 0.14
        static let personTintSelected = 0.26
    }

    enum Typography {
        /// The grand total: SF Rounded, bold, with fixed-width digits so it doesn't jump while counting.
        static let total = Font.system(.largeTitle, design: .rounded).weight(.bold).monospacedDigit()
        /// Person names and their totals.
        static let personHeader = Font.system(.headline, design: .rounded)
        static let chip = Font.footnote.weight(.medium)
        static let caption = Font.caption
    }
}
