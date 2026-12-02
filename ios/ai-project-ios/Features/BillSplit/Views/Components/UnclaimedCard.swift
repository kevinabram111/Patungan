//
//  UnclaimedCard.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import SwiftUI

/// Receipt items and sender-less orders nobody has claimed yet, styled like a person card so the split reads as one list.
/// Tapping an item opens it, where the user ticks who had it or adds someone new.
struct UnclaimedCard: View {
    let items: [OrderItem]
    let selectedItemID: OrderItem.ID?
    let onTapItem: (OrderItem.ID) -> Void

    var body: some View {
        let amount = items.compactMap(\.lineTotal).reduce(0, +)
        Section {
            ForEach(items) { item in
                Button {
                    onTapItem(item.id)
                } label: {
                    ItemRow(item: SplitResult.ShareItem(itemID: item.id, name: item.name, quantity: item.quantity,
                                                        amount: item.lineTotal, sharedWith: 1))
                }
                .buttonStyle(.plain)
                .listRowBackground(item.id == selectedItemID ? DS.Colors.fill : nil)
                .accessibilityHint("Opens the item to say who had it.")
            }
        } header: {
            HStack(spacing: DS.Space.s) {
                DSSymbolAvatar(systemImage: "questionmark")
                Text("Not claimed yet")
                Spacer()
                Text(RupiahFormatter.string(amount))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(amount)))
            }
            .font(DS.Typography.personHeader)
            .foregroundStyle(.primary)
            .textCase(nil)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Not claimed yet, \(RupiahFormatter.string(amount))")
        } footer: {
            Text("Not in anyone's share yet. Tap an item to say who had it.")
        }
    }
}
