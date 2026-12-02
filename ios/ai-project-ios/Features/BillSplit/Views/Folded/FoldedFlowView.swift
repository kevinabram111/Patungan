//
//  FoldedFlowView.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The outer display: paste, then the result. The path comes from the ViewModel, so folding mid-edit lands on the Result screen.
struct FoldedFlowView: View {
    @Bindable var viewModel: BillSplitViewModel

    var body: some View {
        NavigationStack(path: $viewModel.foldedPath) {
            PasteScreen(viewModel: viewModel)
                .navigationDestination(for: BillSplitViewModel.FoldedRoute.self) { _ in
                    ResultScreen(viewModel: viewModel)
                }
        }
    }
}
