//
//  ChatEditor.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The editable chat text, with a sample chat as placeholder.
struct ChatEditor: View {
    @Binding var text: String

    private let placeholder = """
    Andi: nasi goreng 25rb
    Budi: es teh 2x 8rb
    Caca: mie ayam 22rb
    Bareng: pizza 90rb
    Service 5%, PB1 10%
    """

    var body: some View {
        TextEditor(text: $text)
            .font(.body)
            .scrollContentBackground(.hidden)
            .padding(DS.Space.xs)
            .background(DS.Colors.fill, in: RoundedRectangle(cornerRadius: DS.Radius.card))
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, DS.Space.xs + 5)
                        .padding(.vertical, DS.Space.m)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityLabel("Group chat")
    }
}
