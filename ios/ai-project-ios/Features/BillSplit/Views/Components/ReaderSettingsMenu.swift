//
//  ReaderSettingsMenu.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The reader toggle: dummy data or the Mac backend, and what the dummy reader should pretend.
struct ReaderSettingsMenu: View {
    let viewModel: BillSplitViewModel

    var body: some View {
        Menu {
            Picker("Reader", selection: modeBinding) {
                ForEach(ReaderMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            if viewModel.settings.mode == .dummy {
                Picker("Dummy scenario", selection: scenarioBinding) {
                    ForEach(DummyScenario.allCases) { scenario in
                        Text(scenario.title).tag(scenario)
                    }
                }
            } else {
                Button("Check the Mac again", systemImage: "arrow.clockwise") {
                    Task { await viewModel.refreshStatus() }
                }
            }
        } label: {
            Label("Reader", systemImage: "gearshape")
        }
    }

    private var modeBinding: Binding<ReaderMode> {
        Binding { viewModel.settings.mode } set: { viewModel.setMode($0) }
    }

    private var scenarioBinding: Binding<DummyScenario> {
        Binding { viewModel.settings.scenario } set: { viewModel.setScenario($0) }
    }
}
