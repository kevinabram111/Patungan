//
//  FallbackBanner.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// Shown when the Mac couldn't read the chat and a fallback reader did, e.g. "Mac offline, read by the rule-based parser".
struct FallbackBanner: View {
    let reason: UnavailableReason
    let source: ReadSource
    let onRetry: () -> Void

    var body: some View {
        DSBanner(title: "\(reason.shortTitle), so this was read without the Mac",
                 message: "\(reason.explanation) \(source.label). It may be less accurate.") {
            Button("Retry", action: onRetry)
                .buttonStyle(.bordered)
        }
        .accessibilityElement(children: .combine)
    }
}
