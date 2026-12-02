//
//  ReadingProgressView.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// "Reading 12 lines… 4 s" with a Cancel button, shown during a first read.
struct ReadingProgressView: View {
    let started: Date
    let lineCount: Int
    let onCancel: () -> Void

    var body: some View {
        TimelineView(.periodic(from: started, by: 1)) { context in
            let seconds = max(0, Int(context.date.timeIntervalSince(started)))
            VStack(alignment: .leading, spacing: DS.Space.xs) {
                HStack(spacing: DS.Space.s) {
                    ProgressView()
                    Text("Reading \(lineCount) lines… \(seconds) s")
                        .monospacedDigit()
                }
                if seconds >= 10 {
                    Text("Big chats take a little longer.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Button(role: .cancel, action: onCancel) {
                    Label("Cancel", systemImage: "xmark")
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
