//
//  ResultScreen.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The pushed folded screen: the total, one card per person, and Copy summary.
struct ResultScreen: View {
    @Bindable var viewModel: BillSplitViewModel

    var body: some View {
        SplitList(viewModel: viewModel, showsInlineFees: false)
            .navigationTitle("Split")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ResultToolbar(viewModel: viewModel)
            }
    }
}
