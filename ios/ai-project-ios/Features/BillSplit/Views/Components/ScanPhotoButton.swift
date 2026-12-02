//
//  ScanPhotoButton.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import PhotosUI
import SwiftUI

/// Scan: picks chat screenshots or a receipt photo, up to ten at once in the order tapped, and hands them to the ViewModel.
/// While the photos are being read, the button shows a spinner and can't be tapped again.
struct ScanPhotoButton: View {
    let isScanning: Bool
    let onImages: ([Data]) async -> Void
    @State private var selection: [PhotosPickerItem] = []

    var body: some View {
        PhotosPicker(selection: $selection, maxSelectionCount: 10, selectionBehavior: .ordered, matching: .images) {
            if isScanning {
                Label {
                    Text("Reading…")
                } icon: {
                    ProgressView()
                        .controlSize(.small)
                }
            } else {
                Label("Scan", systemImage: "text.viewfinder")
            }
        }
        .disabled(isScanning)
        .accessibilityLabel(isScanning ? "Reading the photos" : "Scan chat screenshots or a receipt")
        .onChange(of: selection) { _, items in
            guard !items.isEmpty else { return }
            Task {
                var images: [Data] = []
                for item in items {
                    // A photo that won't load is passed on as empty data, so the banner still counts it.
                    let data = try? await item.loadTransferable(type: Data.self)
                    images.append(data ?? Data())
                }
                selection = []
                await onImages(images)
            }
        }
    }
}

/// Shown under the input bar when a photo had no chat or receipt the app could read.
struct PhotoProblemBanner: View {
    let failed: Int
    let total: Int
    let onDismiss: () -> Void

    var body: some View {
        DSBanner(title: total == 1 ? "Couldn't read that photo" : "Couldn't read \(failed) of \(total) photos",
                 message: "Use a sharp screenshot of the chat, or a straight-on photo of the whole receipt.") {
            Button("Dismiss", systemImage: "xmark", action: onDismiss)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        }
    }
}
