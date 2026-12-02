//
//  SplitPane.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The split side of the workspace: the live split with fees inline, or what to do before there is one.
struct SplitPane: View {
    @Bindable var viewModel: BillSplitViewModel

    var body: some View {
        if viewModel.hasSplit {
            // The gap between the panes goes into the leading safe area only.
            // The list keeps the system's trailing inset, so its cards stay clear of the vertical toolbar.
            SplitList(viewModel: viewModel, showsInlineFees: true)
                .safeAreaPadding(.leading, DS.Space.m)
        } else {
            ReadStateMessage(viewModel: viewModel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
