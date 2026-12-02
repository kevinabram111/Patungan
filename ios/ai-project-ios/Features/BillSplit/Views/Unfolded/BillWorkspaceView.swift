//
//  BillWorkspaceView.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The inner display: the chat on one side and the live split on the other, arranged by ArrangementView.
/// The chat is the primary view, so it sits first (left in landscape, on top in portrait).
struct BillWorkspaceView: View {
    @Bindable var viewModel: BillSplitViewModel

    var body: some View {
        NavigationStack {
            ArrangementView {
                ChatPane(viewModel: viewModel)
            } secondary: {
                SplitPane(viewModel: viewModel)
            }
            .arrangementViewStyle(.split)
            // Both panes share one navigation bar, and its title collapses whenever the split scrolls.
            // The title is shown by the chat pane instead, so the bar has none to collapse.
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                WorkspaceToolbar(viewModel: viewModel)
            }
        }
    }
}
