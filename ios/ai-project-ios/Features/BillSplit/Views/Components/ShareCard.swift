//
//  ShareCard.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 29/11/26.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The split as one image to share: the total, each person's card, anything not claimed yet, and a small Patungan mark.
/// It is built from plain stacks rather than the split's List, because ImageRenderer can't draw a List.
/// It always draws in light mode at a phone's width, so the image reads the same in any chat it lands in.
struct ShareCard: View {
    let name: String
    let split: SplitResult
    let fees: FeeSettings
    let people: [String]
    let unclaimed: [OrderItem]

    /// The image's width in points, about a phone screen.
    static let width: CGFloat = 390

    var body: some View {
        let palette = PersonPalette(people: people)
        VStack(alignment: .leading, spacing: DS.Space.m) {
            card {
                VStack(alignment: .leading, spacing: DS.Space.s) {
                    Text("\(name) · \(peopleText)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(RupiahFormatter.string(split.total))
                        .font(DS.Typography.total)
                    ShareBar(shares: split.shares, palette: palette)
                    DashedLine()
                        .stroke(.tertiary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .frame(height: 2)
                    HStack(alignment: .firstTextBaseline) {
                        Text(fees.summaryText)
                        Spacer(minLength: DS.Space.xs)
                        Text(split.feeDifferenceText)
                            .monospacedDigit()
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }

            ForEach(split.shares) { share in
                card {
                    VStack(alignment: .leading, spacing: DS.Space.s) {
                        HStack(spacing: DS.Space.s) {
                            DSAvatar(name: share.person, color: palette.color(for: share.person) ?? .secondary)
                            Text(share.person)
                            Spacer()
                            Text(RupiahFormatter.string(share.total))
                                .monospacedDigit()
                        }
                        .font(DS.Typography.personHeader)
                        Divider()
                        ForEach(share.items) { item in
                            ItemRow(item: item)
                        }
                        Divider()
                        LabeledContent("Subtotal", value: RupiahFormatter.string(share.subtotal))
                            .foregroundStyle(.secondary)
                        if share.fees != 0 {
                            LabeledContent(share.fees > 0 ? "Fees and tax" : "Discount and fees",
                                           value: RupiahFormatter.string(share.fees))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            if !unclaimed.isEmpty {
                card {
                    VStack(alignment: .leading, spacing: DS.Space.s) {
                        HStack(spacing: DS.Space.s) {
                            DSSymbolAvatar(systemImage: "questionmark")
                            Text("Not claimed yet")
                            Spacer()
                            Text(RupiahFormatter.string(unclaimed.compactMap(\.lineTotal).reduce(0, +)))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        .font(DS.Typography.personHeader)
                        Divider()
                        ForEach(unclaimed) { item in
                            ItemRow(item: SplitResult.ShareItem(itemID: item.id, name: item.name, quantity: item.quantity,
                                                                amount: item.lineTotal, sharedWith: 1))
                        }
                    }
                }
            }

            Label("Split with Patungan", systemImage: "person.2.fill")
                .font(DS.Typography.caption)
                .foregroundStyle(DS.Colors.brand)
                .frame(maxWidth: .infinity)
        }
        .padding(DS.Space.m)
        .frame(width: Self.width)
        .background(DS.Colors.groupedBackground)
    }

    private var peopleText: String {
        split.shares.count == 1 ? "1 person" : "\(split.shares.count) people"
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(DS.Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.Colors.card, in: RoundedRectangle(cornerRadius: DS.Radius.card))
    }

    #if canImport(UIKit)
    /// Draws the card as an image at the given scale, in light mode.
    static func image(name: String, split: SplitResult, fees: FeeSettings, people: [String], unclaimed: [OrderItem],
                      scale: CGFloat) -> UIImage? {
        let card = ShareCard(name: name, split: split, fees: fees, people: people, unclaimed: unclaimed)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: card)
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        return renderer.uiImage
    }
    #endif
}

/// Share: opens the share sheet with the split as an image, for WhatsApp, Photos, AirDrop and the rest.
/// The image is drawn again only when the split changes, so the sheet opens the moment the button is tapped.
struct ShareSplitButton: View {
    let viewModel: BillSplitViewModel
    @Environment(\.displayScale) private var displayScale
    @State private var image: Image?

    /// Everything the image shows; when it changes, the image is drawn again.
    private struct Snapshot: Equatable {
        var name: String
        var split: SplitResult
        var fees: FeeSettings
        var people: [String]
        var unclaimed: [OrderItem]
    }

    var body: some View {
        let snapshot = Snapshot(name: viewModel.billName, split: viewModel.split, fees: viewModel.bill.fees,
                                people: viewModel.bill.people, unclaimed: viewModel.bill.unclaimedItems)
        Group {
            if let image, viewModel.hasSplit {
                ShareLink(item: image, subject: Text(viewModel.billName),
                          preview: SharePreview("Patungan · \(viewModel.billName)", image: image)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
            } else {
                Button("Share", systemImage: "square.and.arrow.up") {}
                    .disabled(true)
            }
        }
        .task(id: snapshot) {
            image = render(snapshot)
        }
    }

    private func render(_ snapshot: Snapshot) -> Image? {
        #if canImport(UIKit)
        guard viewModel.hasSplit,
              let uiImage = ShareCard.image(name: snapshot.name, split: snapshot.split, fees: snapshot.fees,
                                            people: snapshot.people, unclaimed: snapshot.unclaimed,
                                            scale: min(displayScale, 3)) else { return nil }
        return Image(uiImage: uiImage)
        #else
        return nil
        #endif
    }
}
