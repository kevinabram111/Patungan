//
//  BillToolbars.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The folded Paste screen's toolbar: Split as the prominent action, then the Reader menu.
/// The fee chips under the editor open the Fees sheet, so the toolbar doesn't repeat it.
struct PasteToolbar: ToolbarContent {
    let viewModel: BillSplitViewModel

    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            SplitToolbarButton(viewModel: viewModel)
        }
        ToolbarItem(placement: .topBarTrailing) {
            ReaderSettingsMenu(viewModel: viewModel)
        }
    }
}

/// Split in the toolbar. A horizontal bar shows the word "Split"; the Duo's vertical bar shows the icon, with the title kept for VoiceOver.
struct SplitToolbarButton: View {
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge
    let viewModel: BillSplitViewModel

    var body: some View {
        Group {
            if toolbarVerticalEdge == nil {
                Button("Split") {
                    viewModel.read()
                }
            } else {
                Button("Split", systemImage: "person.2") {
                    viewModel.read()
                }
            }
        }
        .buttonStyle(.borderedProminent)
        .disabled(!viewModel.canRead)
    }
}

/// The folded Result screen's toolbar: Copy summary is the prominent action, with Share as an image beside it.
struct ResultToolbar: ToolbarContent {
    let viewModel: BillSplitViewModel

    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            CopySummaryButton(viewModel: viewModel)
                .buttonStyle(.borderedProminent)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            ShareSplitButton(viewModel: viewModel)
            NeedsALookButton(viewModel: viewModel)
            Button("Fees", systemImage: "percent") {
                viewModel.showingFees = true
            }
            Button("Re-read all", systemImage: "arrow.clockwise") {
                viewModel.rereadAll()
            }
            .disabled(viewModel.isReading)
            ReaderSettingsMenu(viewModel: viewModel)
        }
    }
}

/// The unfolded workspace's toolbar: Copy summary, Share as an image, Needs a look, Re-read all and the Reader menu.
/// Paste and Try a sample sit above the chat instead, the same as on the folded display.
struct WorkspaceToolbar: ToolbarContent {
    let viewModel: BillSplitViewModel

    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            CopySummaryButton(viewModel: viewModel)
                .buttonStyle(.borderedProminent)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            ShareSplitButton(viewModel: viewModel)
            NeedsALookButton(viewModel: viewModel)
            Button("Re-read all", systemImage: "arrow.clockwise") {
                viewModel.rereadAll()
            }
            .disabled(!viewModel.canRead || !viewModel.hasSplit)
            ReaderSettingsMenu(viewModel: viewModel)
        }
    }
}

/// Opens the Needs a look list; its badge counts what needs the user's eye.
struct NeedsALookButton: View {
    let viewModel: BillSplitViewModel

    var body: some View {
        let count = viewModel.issues.count
        Button("Needs a look", systemImage: "exclamationmark.bubble") {
            viewModel.issuesExpanded.toggle()
        }
        .badge(count)
        .disabled(count == 0)
    }
}
