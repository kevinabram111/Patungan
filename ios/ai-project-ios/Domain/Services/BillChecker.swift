//
//  BillChecker.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Lists what needs the user's eye: unclaimed receipt items, items without a price, unclear lines and a total that doesn't match.
nonisolated enum BillChecker {
    static func issues(in bill: Bill, split: SplitResult, lines: [ChatLine]) -> [BillIssue] {
        var issues: [BillIssue] = []
        var linesWithItemIssues = Set<Int>()

        let unclaimed = bill.unclaimedItems
        if !unclaimed.isEmpty {
            let amount = unclaimed.compactMap(\.lineTotal).reduce(0, +)
            let title = unclaimed.count == 1 ? "1 item isn't claimed yet" : "\(unclaimed.count) items aren't claimed yet"
            issues.append(BillIssue(kind: .unclaimedItems(count: unclaimed.count), title: title,
                                    detail: "\(RupiahFormatter.string(amount)) isn't in anyone's share. Tap to say who had it."))
        }

        for item in bill.items where item.lineTotal == nil && !item.owners.isEmpty {
            let owners = item.owners.joined(separator: ", ")
            issues.append(BillIssue(kind: .unpricedItem(item.id), title: "\(item.name) has no price",
                                    detail: owners.isEmpty ? "Tap to add a price." : "For \(owners). Tap to add a price."))
            if let line = item.sourceLine { linesWithItemIssues.insert(line) }
        }

        for line in lines {
            guard case .unclear(let reason) = bill.lineStatuses[line.number], !linesWithItemIssues.contains(line.number) else {
                continue
            }
            issues.append(BillIssue(kind: .unclearLine(line.number), title: reason,
                                    detail: "Line \(line.number): \(ChatPreprocessor.display(line))"))
        }

        // Unclaimed items already explain a gap, so the total is compared only once everything is claimed.
        if let stated = bill.statedTotal, stated != split.total, stated != split.subtotal, !bill.items.isEmpty, unclaimed.isEmpty {
            issues.append(BillIssue(kind: .totalMismatch(stated: stated, computed: split.total),
                                    title: "The chat says \(RupiahFormatter.string(stated))",
                                    detail: "The split adds up to \(RupiahFormatter.string(split.total))."))
        }
        return issues
    }
}
