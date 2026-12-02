//
//  NeedsALookBanner.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// Lists the lines and prices the reader couldn't place; tapping one jumps to it.
struct NeedsALookBanner: View {
    let issues: [BillIssue]
    @Binding var isExpanded: Bool
    let onSelect: (BillIssue) -> Void

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            ForEach(issues) { issue in
                Button {
                    onSelect(issue)
                } label: {
                    VStack(alignment: .leading, spacing: DS.Space.xxs) {
                        Text(issue.title)
                            .font(.subheadline.weight(.semibold))
                        Text(issue.detail)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        } label: {
            DSBanner(title: issues.count == 1 ? "1 thing needs a look" : "\(issues.count) things need a look",
                     message: "Tap one to fix it.")
        }
    }
}
