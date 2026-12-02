//
//  SplitList.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The split itself: the total, banners, one card per person, any unclaimed receipt items and the bill's totals.
/// The folded Result screen and the unfolded split pane both show it, so they never differ.
struct SplitList: View {
    @Bindable var viewModel: BillSplitViewModel
    /// The unfolded pane shows the fees inline; the folded flow uses a sheet.
    var showsInlineFees: Bool

    var body: some View {
        let split = viewModel.split
        let issues = viewModel.issues
        let palette = PersonPalette(people: viewModel.bill.people)
        let isUpdating = viewModel.readState == .updating
        let unclaimed = viewModel.bill.unclaimedItems
        List {
            Section {
                TotalHeader(name: viewModel.billName, split: split, fees: viewModel.bill.fees, palette: palette,
                            readState: viewModel.readState, status: viewModel.readerStatus) { newName in
                    viewModel.renameBill(newName)
                }
            }
            if case .fellBack(let source, let reason) = viewModel.readState {
                Section {
                    FallbackBanner(reason: reason, source: source) { viewModel.rereadAll() }
                }
            }
            if !issues.isEmpty {
                Section {
                    NeedsALookBanner(issues: issues, isExpanded: $viewModel.issuesExpanded) { issue in
                        handle(issue)
                    }
                }
            }
            ForEach(split.shares) { share in
                PersonCard(share: share, color: palette.color(for: share.person) ?? .secondary,
                           selectedItemID: viewModel.selectedItemID) { itemID in
                    viewModel.select(itemID)
                    viewModel.edit(itemID)
                } onRename: { newName in
                    viewModel.renamePerson(share.person, to: newName)
                }
            }
            if !unclaimed.isEmpty {
                UnclaimedCard(items: unclaimed, selectedItemID: viewModel.selectedItemID) { itemID in
                    viewModel.select(itemID)
                    viewModel.edit(itemID)
                }
            }
            if showsInlineFees {
                Section("Fees") {
                    FeeSettingsFields(fees: $viewModel.fees)
                }
            }
            Section("Bill") {
                LabeledContent("Items", value: RupiahFormatter.string(split.subtotal))
                if split.discount > 0 {
                    LabeledContent("Discount", value: RupiahFormatter.string(-split.discount))
                }
                if split.service > 0 {
                    LabeledContent("Service", value: RupiahFormatter.string(split.service))
                }
                if split.tax > 0 {
                    LabeledContent("Tax", value: RupiahFormatter.string(split.tax))
                }
                if split.delivery > 0 {
                    LabeledContent("Delivery", value: RupiahFormatter.string(split.delivery))
                }
                LabeledContent("Total", value: RupiahFormatter.string(split.total))
                    .font(.headline)
            }
        }
        .animation(.snappy, value: split)
        .opacity(isUpdating ? 0.7 : 1)
        .overlay(alignment: .top) {
            if isUpdating {
                Label("Updating…", systemImage: "arrow.triangle.2.circlepath")
                    .symbolEffect(.rotate, options: .repeating)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, DS.Space.m)
                    .padding(.vertical, DS.Space.xs)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, DS.Space.xs)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.default, value: isUpdating)
        .sensoryFeedback(trigger: split.total) { oldTotal, newTotal in
            // A first split lands with a success tap; later changes (edits, re-reads) get a light tick.
            oldTotal == 0 && newTotal > 0 ? .success : .selection
        }
    }

    private func handle(_ issue: BillIssue) {
        switch issue.kind {
        case .unpricedItem(let itemID):
            viewModel.select(itemID)
            viewModel.edit(itemID)
        case .unclearLine(let line):
            viewModel.selectLine(line)
        case .totalMismatch:
            viewModel.showingFees = true
        case .unclaimedItems:
            if let first = viewModel.bill.unclaimedItems.first {
                viewModel.select(first.id)
                viewModel.edit(first.id)
            }
        }
    }
}

/// The totals card, styled like a struk: the grand total, a share bar in each person's colour, a tear line, then fees and who read the chat.
private struct TotalHeader: View {
    let name: String
    let split: SplitResult
    let fees: FeeSettings
    let palette: PersonPalette
    let readState: BillSplitViewModel.ReadState
    let status: BillSplitViewModel.ReaderStatus
    let onRename: (String) -> Void
    @State private var renaming = false
    @State private var draftName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            Button {
                draftName = name
                renaming = true
            } label: {
                HStack(spacing: DS.Space.xxs) {
                    Text("\(name) · \(peopleText)")
                    Image(systemName: "pencil")
                        .font(.caption)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(name), rename bill")
            .alert("Rename bill", isPresented: $renaming) {
                TextField("Makan siang", text: $draftName)
                Button("Save") { onRename(draftName) }
                Button("Cancel", role: .cancel) {}
            }
            Text(RupiahFormatter.string(split.total))
                .font(DS.Typography.total)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText(value: Double(split.total)))
                .accessibilityLabel("Total \(RupiahFormatter.string(split.total))")
            ShareBar(shares: split.shares, palette: palette)
            DashedLine()
                .stroke(.tertiary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .frame(height: 2)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline) {
                Text(feeSummary)
                Spacer(minLength: DS.Space.xs)
                Text(feeDifference)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(split.total - split.subtotal)))
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            if let source {
                Text(source.label)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, DS.Space.xs)
    }

    private var peopleText: String {
        switch split.shares.count {
        case 0: return "no one yet"
        case 1: return "1 person"
        default: return "\(split.shares.count) people"
        }
    }

    private var source: ReadSource? {
        switch readState {
        case .done(let source), .fellBack(let source, _): return source
        default: return nil
        }
    }

    private var feeSummary: String {
        fees.summaryText
    }

    private var feeDifference: String {
        split.feeDifferenceText
    }
}

extension FeeSettings {
    /// For example, "Service 5% · PB1 10% · Ongkir Rp12.000", or "No fees".
    var summaryText: String {
        var parts: [String] = []
        if servicePercent > 0 { parts.append("Service \(servicePercent.formatted())%") }
        if taxPercent > 0 { parts.append("PB1 \(taxPercent.formatted())%") }
        if delivery > 0 { parts.append("Ongkir \(RupiahFormatter.string(delivery))") }
        if discountKind == .amount && discountValue > 0 {
            parts.append("Diskon \(RupiahFormatter.string(Int(discountValue)))")
        } else if discountKind == .percent && discountValue > 0 {
            parts.append("Diskon \(discountValue.formatted())%")
        }
        return parts.isEmpty ? "No fees" : parts.joined(separator: " · ")
    }
}

extension SplitResult {
    /// What fees and discounts add to the items, e.g. "+Rp12.500" or "−Rp15.000".
    var feeDifferenceText: String {
        let difference = total - subtotal
        return difference > 0 ? "+" + RupiahFormatter.string(difference) : RupiahFormatter.string(difference)
    }
}

/// Each person's part of the total as a slice of one bar, in their colour.
struct ShareBar: View {
    let shares: [SplitResult.Share]
    let palette: PersonPalette

    var body: some View {
        GeometryReader { proxy in
            let total = max(1, shares.reduce(0) { $0 + max($1.total, 0) })
            let spacing: CGFloat = 2
            let available = max(0, proxy.size.width - spacing * CGFloat(max(shares.count - 1, 0)))
            HStack(spacing: spacing) {
                ForEach(shares) { share in
                    Rectangle()
                        .fill(palette.color(for: share.person) ?? .secondary)
                        .frame(width: available * CGFloat(max(share.total, 0)) / CGFloat(total))
                }
            }
        }
        .frame(height: DS.Space.xs)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}
