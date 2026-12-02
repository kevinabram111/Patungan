//
//  FeeSettingsView.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The fee fields, used inline in the unfolded split and inside the folded Fees sheet.
struct FeeSettingsFields: View {
    @Binding var fees: FeeSettings

    var body: some View {
        LabeledContent("Service") {
            PercentField(value: $fees.servicePercent)
        }
        LabeledContent("Tax (PB1)") {
            PercentField(value: $fees.taxPercent)
        }
        Toggle("Tax on service too", isOn: $fees.taxOnService)
        LabeledContent("Delivery (split equally)") {
            TextField("Rp0", value: $fees.delivery, format: .number)
                .multilineTextAlignment(.trailing)
                .keyboardType(.numberPad)
                .frame(maxWidth: 140)
        }
        Picker("Discount", selection: $fees.discountKind) {
            Text("None").tag(FeeSettings.DiscountKind.off)
            Text("Amount").tag(FeeSettings.DiscountKind.amount)
            Text("Percent").tag(FeeSettings.DiscountKind.percent)
        }
        if fees.discountKind == .amount {
            LabeledContent("Discount amount") {
                TextField("Rp0", value: $fees.discountValue, format: .number)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.numberPad)
                    .frame(maxWidth: 140)
            }
        } else if fees.discountKind == .percent {
            LabeledContent("Discount") {
                PercentField(value: $fees.discountValue)
            }
        }
    }
}

/// A number field followed by a percent sign.
private struct PercentField: View {
    @Binding var value: Double

    var body: some View {
        HStack(spacing: DS.Space.xxs) {
            TextField("0", value: $value, format: .number)
                .multilineTextAlignment(.trailing)
                .keyboardType(.decimalPad)
                .frame(maxWidth: 80)
            Text("%")
                .foregroundStyle(.secondary)
        }
    }
}

/// The Fees sheet on the folded display.
struct FeeSettingsSheet: View {
    @Bindable var viewModel: BillSplitViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FeeSettingsFields(fees: $viewModel.fees)
                } footer: {
                    Text("Found in the chat where possible. Changes here stay when the chat is read again.")
                }
                Section {
                    Button("Use the fees from the chat") {
                        viewModel.resetFeesToChat()
                    }
                }
            }
            .navigationTitle("Fees")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
    }
}

/// A row of chips that sums up the fees; tapping it opens the Fees settings.
struct FeeChipsRow: View {
    let fees: FeeSettings
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.Space.xs) {
                    ForEach(chips, id: \.self) { chip in
                        DSChip(text: chip)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Fees: \(chips.joined(separator: ", "))")
        .accessibilityHint("Opens the service, tax, delivery and discount settings.")
    }

    private var chips: [String] {
        var chips: [String] = []
        if fees.servicePercent > 0 { chips.append("Service \(fees.servicePercent.formatted())%") }
        if fees.taxPercent > 0 { chips.append("PB1 \(fees.taxPercent.formatted())%") }
        if fees.delivery > 0 { chips.append("Ongkir \(RupiahFormatter.string(fees.delivery))") }
        if fees.discountKind == .amount && fees.discountValue > 0 {
            chips.append("Diskon \(RupiahFormatter.string(Int(fees.discountValue)))")
        } else if fees.discountKind == .percent && fees.discountValue > 0 {
            chips.append("Diskon \(fees.discountValue.formatted())%")
        }
        return chips.isEmpty ? ["Add fees"] : chips
    }
}
