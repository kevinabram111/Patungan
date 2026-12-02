//
//  PersonCard.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// One person's share: their colour, items, subtotal, fees and total. VoiceOver reads the header as "Andi, Rp63.525".
/// Tapping the name renames the person, e.g. "Teman" from a one-to-one screenshot.
struct PersonCard: View {
    let share: SplitResult.Share
    let color: Color
    let selectedItemID: OrderItem.ID?
    let onTapItem: (OrderItem.ID) -> Void
    let onRename: (String) -> Void
    @State private var renaming = false
    @State private var draftName = ""

    var body: some View {
        Section {
            ForEach(share.items) { item in
                Button {
                    onTapItem(item.itemID)
                } label: {
                    ItemRow(item: item)
                }
                .buttonStyle(.plain)
                .listRowBackground(item.itemID == selectedItemID ? color.opacity(DS.Colors.personTint) : nil)
                .accessibilityHint("Opens the item to change its price, quantity or who shares it.")
            }
            LabeledContent("Subtotal", value: RupiahFormatter.string(share.subtotal))
                .foregroundStyle(.secondary)
            if share.fees != 0 {
                LabeledContent(share.fees > 0 ? "Fees and tax" : "Discount and fees", value: RupiahFormatter.string(share.fees))
                    .foregroundStyle(.secondary)
            }
        } header: {
            Button {
                draftName = share.person
                renaming = true
            } label: {
                HStack(spacing: DS.Space.s) {
                    DSAvatar(name: share.person, color: color)
                    Text(share.person)
                    Image(systemName: "pencil")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(RupiahFormatter.string(share.total))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(share.total)))
                }
                .font(DS.Typography.personHeader)
                .foregroundStyle(.primary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .textCase(nil)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(share.person), \(RupiahFormatter.string(share.total))")
            .accessibilityHint("Renames this person.")
            .accessibilityAddTraits(.isButton)
            .alert("Rename \(share.person)", isPresented: $renaming) {
                TextField("Name", text: $draftName)
                    .textInputAutocapitalization(.words)
                Button("Save") { onRename(draftName) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Their chat lines and items move to the new name.")
            }
        }
    }
}
