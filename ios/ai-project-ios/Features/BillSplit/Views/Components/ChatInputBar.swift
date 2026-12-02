//
//  ChatInputBar.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// Paste, Try a sample, Scan and Clear, above the chat editor on both displays.
/// They live in the content rather than the toolbar: PasteButton is a system control with its own background, so it can't join a vertical bar.
/// On a narrow screen, Try a sample and Scan drop their titles so the row stays on one line.
struct ChatInputBar: View {
    let showsClear: Bool
    let isScanning: Bool
    let onPaste: (String) -> Void
    let onSample: (SampleChat) -> Void
    let onPhotos: ([Data]) async -> Void
    let onClear: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DS.Space.s) {
                paste
                sample
                scan
                Spacer(minLength: 0)
                clear
            }
            HStack(spacing: DS.Space.s) {
                paste
                sample
                    .labelStyle(.iconOnly)
                scan
                    .labelStyle(.iconOnly)
                Spacer(minLength: 0)
                clear
            }
        }
    }

    private var paste: some View {
        PasteButton(payloadType: String.self) { strings in
            if let text = strings.first {
                onPaste(text)
            }
        }
    }

    private var sample: some View {
        SampleMenu(onPick: onSample)
            .buttonStyle(.bordered)
    }

    private var scan: some View {
        ScanPhotoButton(isScanning: isScanning, onImages: onPhotos)
            .buttonStyle(.bordered)
    }

    @ViewBuilder
    private var clear: some View {
        if showsClear {
            Button("Clear", systemImage: "xmark.circle", action: onClear)
                .labelStyle(.iconOnly)
        }
    }
}

/// The main action in the content: a full-width "Split bill" button that new users can't miss.
struct SplitBillButton: View {
    let viewModel: BillSplitViewModel

    var body: some View {
        Button {
            viewModel.read()
        } label: {
            Label("Split bill", systemImage: "person.2")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(!viewModel.canRead)
    }
}
