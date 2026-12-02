//
//  SampleMenu.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The Try a sample menu: the five everyday chats first, then the edge cases.
struct SampleMenu: View {
    let onPick: (SampleChat) -> Void

    var body: some View {
        Menu {
            Section("Everyday chats") {
                ForEach(SampleChats.core) { sample in
                    Button(sample.title) { onPick(sample) }
                }
            }
            Section("Edge cases") {
                ForEach(SampleChats.edgeCases) { sample in
                    Button(sample.title) { onPick(sample) }
                }
            }
        } label: {
            Label("Try a sample", systemImage: "text.bubble")
        }
    }
}
