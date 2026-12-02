//
//  BillSplitRootView.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// Owns the ViewModel and picks the layout from the size class: compact width gets the folded flow, regular width the workspace.
/// Sheets and the Undo toast hang here, above both layouts, so folding or unfolding never closes them.
struct BillSplitRootView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var viewModel: BillSplitViewModel

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: BillSplitViewModel(dependencies: dependencies))
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        Group {
            if horizontalSizeClass == .regular {
                BillWorkspaceView(viewModel: viewModel)
            } else {
                FoldedFlowView(viewModel: viewModel)
            }
        }
        .onChange(of: viewModel.chatText) {
            viewModel.chatTextDidChange()
        }
        .task {
            await viewModel.refreshStatus()
        }
        .sheet(item: $viewModel.editingItem) { item in
            ItemEditSheet(item: item, people: viewModel.bill.people) { edited in
                viewModel.update(edited)
            } onDelete: { removed in
                viewModel.delete(removed)
            }
        }
        .sheet(isPresented: $viewModel.showingFees) {
            FeeSettingsSheet(viewModel: viewModel)
        }
        .overlay(alignment: .bottom) {
            if let undo = viewModel.undo {
                DSToast(message: undo.message, actionTitle: "Undo") {
                    viewModel.performUndo()
                }
                .padding(DS.Space.m)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: undo) {
                    // The toast goes away on its own after a few seconds; a newer delete starts the wait again.
                    do {
                        try await Task.sleep(for: .seconds(5))
                    } catch {
                        return
                    }
                    viewModel.dismissUndo()
                }
            }
        }
        .animation(.snappy, value: viewModel.undo)
        .tint(Color.patungan)
    }
}

#Preview("Dummy data") {
    BillSplitRootView(dependencies: .live)
}
