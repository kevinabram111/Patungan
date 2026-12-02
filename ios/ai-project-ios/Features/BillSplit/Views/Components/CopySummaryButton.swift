//
//  CopySummaryButton.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Copies one line per person ("Andi: Rp63.525") to paste back into the group chat.
struct CopySummaryButton: View {
    let viewModel: BillSplitViewModel
    @State private var copied = false

    var body: some View {
        let title = copied ? "Copied" : "Copy summary"
        Button(title, systemImage: copied ? "checkmark" : "doc.on.doc") {
            copy()
        }
        .disabled(!viewModel.hasSplit)
    }

    private func copy() {
        #if canImport(UIKit)
        UIPasteboard.general.string = viewModel.summaryText()
        #endif
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }
}
