//
//  ReaderStatusChip.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// A small chip that says who reads the chat: dummy data, Sahabat-AI on the Mac, or Mac offline.
struct ReaderStatusChip: View {
    let status: BillSplitViewModel.ReaderStatus

    var body: some View {
        DSChip(text: status.title)
            .foregroundStyle(.secondary)
            .accessibilityLabel("Reader: \(status.title)")
    }
}
