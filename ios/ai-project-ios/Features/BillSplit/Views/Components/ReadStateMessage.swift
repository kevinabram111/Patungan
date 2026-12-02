//
//  ReadStateMessage.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// What to show instead of a split: progress, photos being read, an empty state, or why the read failed.
struct ReadStateMessage: View {
    let viewModel: BillSplitViewModel

    var body: some View {
        switch viewModel.readState {
        case .reading(let started, let lineCount):
            ReadingProgressView(started: started, lineCount: lineCount) { viewModel.cancelRead() }
                .padding()
        case .noOrders:
            ContentUnavailableView {
                Label("No orders in this chat yet", systemImage: "text.bubble")
            } description: {
                Text("It looks like chit-chat. Lines like \"Andi: nasi goreng 25rb\" become the split.")
            }
        case .tooLong(let limit):
            ContentUnavailableView {
                Label("Paste just the order part of the chat", systemImage: "scissors")
            } description: {
                Text("This chat has more than \(limit) lines, so nothing was sent.")
            }
        case .failed(let reason):
            ContentUnavailableView {
                Label("Couldn't read the chat", systemImage: "exclamationmark.triangle")
            } description: {
                Text("\(reason.explanation) Your chat text is still here.")
            } actions: {
                Button("Retry") { viewModel.retry() }
                    .buttonStyle(.borderedProminent)
            }
        default:
            if viewModel.isScanningPhotos {
                ContentUnavailableView {
                    VStack(spacing: DS.Space.s) {
                        ProgressView()
                        Text("Reading the photos")
                    }
                } description: {
                    Text("Photos are read on this iPhone and never uploaded.")
                }
            } else if viewModel.chatText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ContentUnavailableView {
                    VStack(spacing: DS.Space.s) {
                        ChatToReceiptIllustration()
                        Text("Paste the group order")
                    }
                } description: {
                    Text("Paste the chat where everyone ordered, scan screenshots of it or the receipt, or try a sample. Everyone's share shows up here.")
                }
            } else {
                ContentUnavailableView {
                    VStack(spacing: DS.Space.s) {
                        ChatToReceiptIllustration()
                        Text("Ready to split")
                    }
                } description: {
                    Text("Tap Split bill to see everyone's share.")
                }
            }
        }
    }
}
