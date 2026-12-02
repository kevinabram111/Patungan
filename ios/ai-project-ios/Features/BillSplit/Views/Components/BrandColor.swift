//
//  BrandColor.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Patungan's one brand colour, a pandan green, used as the app's tint for its main actions.
/// Everything else stays neutral, as Apple's Liquid Glass guidance recommends.
extension Color {
    static let patungan: Color = {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.27, green: 0.78, blue: 0.53, alpha: 1)
                : UIColor(red: 0.10, green: 0.55, blue: 0.35, alpha: 1)
        })
        #else
        return Color(red: 0.10, green: 0.55, blue: 0.35)
        #endif
    }()
}

/// A chat bubble turning into a receipt, for the empty states.
struct ChatToReceiptIllustration: View {
    var body: some View {
        HStack(spacing: DS.Space.s) {
            Image(systemName: "bubble.left.and.text.bubble.right.fill")
                .font(.system(size: 34))
                .foregroundStyle(.secondary)
            Image(systemName: "arrow.right")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.tertiary)
            Image(systemName: "list.bullet.rectangle.portrait.fill")
                .font(.system(size: 34))
                .foregroundStyle(Color.patungan)
        }
        .symbolRenderingMode(.hierarchical)
        .accessibilityHidden(true)
    }
}
