//
//  PersonPalette.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// Gives each person a stable colour, in the order they appear on the bill, so the chat, the share bar and the cards match.
/// Colour is never the only signal: every coloured mark sits next to the person's name.
struct PersonPalette {
    /// No greens (the brand colour) and no orange (the warning colour), so a person's colour never reads as a status.
    static let colors: [Color] = [.purple, .blue, .pink, .indigo, .teal, .brown, .cyan]

    let people: [String]

    func color(for person: String?) -> Color? {
        guard let person,
              let index = people.firstIndex(where: { $0.caseInsensitiveCompare(person) == .orderedSame })
        else { return nil }
        return Self.colors[index % Self.colors.count]
    }
}

/// A horizontal line drawn with dashes, like the tear line on a receipt.
struct DashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
