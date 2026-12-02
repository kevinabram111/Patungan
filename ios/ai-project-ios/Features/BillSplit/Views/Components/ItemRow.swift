//
//  ItemRow.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// One item inside a person card: name, quantity, who shares it and this person's amount.
struct ItemRow: View {
    let item: SplitResult.ShareItem

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: DS.Space.xxs / 2) {
                Text(item.quantity > 1 ? "\(item.name) ×\(item.quantity)" : item.name)
                if item.sharedWith > 1 {
                    Text("Shared by \(item.sharedWith)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            if let amount = item.amount {
                Text(RupiahFormatter.string(amount))
                    .monospacedDigit()
            } else {
                Text("No price")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(DS.Colors.attention)
            }
        }
        .contentShape(Rectangle())
    }
}
