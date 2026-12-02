//
//  PasteScreen.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The first folded screen: paste or type the chat, or scan screenshots or a receipt, check the fees, then Split bill.
struct PasteScreen: View {
    @Bindable var viewModel: BillSplitViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            ChatInputBar(showsClear: !viewModel.chatText.isEmpty, isScanning: viewModel.isScanningPhotos) { text in
                viewModel.paste(text)
            } onSample: { sample in
                viewModel.loadSample(sample)
            } onPhotos: { images in
                await viewModel.importPhotos(images)
            } onClear: {
                viewModel.clearChat()
            }
            if case .unreadable(let failed, let total) = viewModel.photoScan {
                PhotoProblemBanner(failed: failed, total: total) {
                    viewModel.dismissPhotoProblem()
                }
            }
            ChatEditor(text: $viewModel.chatText)
            FeeChipsRow(fees: viewModel.fees) {
                viewModel.showingFees = true
            }
            if !viewModel.hasSplit && !viewModel.isReading {
                SplitBillButton(viewModel: viewModel)
            }
            status
        }
        .padding(DS.Space.m)
        .navigationTitle("Patungan")
        .toolbar {
            PasteToolbar(viewModel: viewModel)
        }
    }

    @ViewBuilder
    private var status: some View {
        switch viewModel.readState {
        case .reading(let started, let lineCount):
            ReadingProgressView(started: started, lineCount: lineCount) { viewModel.cancelRead() }
        case .noOrders:
            Label("No orders in this chat yet. Lines like \"Andi: nasi goreng 25rb\" become the split.", systemImage: "text.bubble")
                .foregroundStyle(.secondary)
        case .tooLong(let limit):
            Label("Paste just the order part of the chat (up to \(limit) lines).", systemImage: "scissors")
                .foregroundStyle(DS.Colors.attention)
        case .failed(let reason):
            HStack {
                Label(reason.explanation, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(DS.Colors.attention)
                Spacer(minLength: 8)
                Button("Retry") { viewModel.retry() }
                    .buttonStyle(.bordered)
            }
        case .done, .fellBack, .updating:
            if viewModel.hasSplit {
                Button {
                    viewModel.showingResult = true
                } label: {
                    Label("Show the split · \(RupiahFormatter.string(viewModel.split.total))", systemImage: "chevron.right")
                }
            }
        case .idle:
            ReaderStatusChip(status: viewModel.readerStatus)
        }
    }
}
