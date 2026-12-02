//
//  DesignComponents.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// A text-only capsule for short facts: fees, the reader mode, a note line in the chat.
struct DSChip: View {
    let text: String
    var isSelected = false

    var body: some View {
        Text(text)
            .font(DS.Typography.chip)
            .lineLimit(1)
            .padding(.horizontal, DS.Space.s)
            .padding(.vertical, DS.Space.xxs + 2)
            .background(DS.Colors.fill, in: Capsule())
            .overlay {
                if isSelected {
                    Capsule().stroke(DS.Colors.brand, lineWidth: 2)
                }
            }
    }
}

/// The one banner style, for anything that needs the user's attention.
struct DSBanner<Trailing: View>: View {
    let title: String
    var message: String?
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .top, spacing: DS.Space.s) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(DS.Colors.attention)
            VStack(alignment: .leading, spacing: DS.Space.xxs) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                if let message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: DS.Space.xs)
            trailing()
        }
    }
}

extension DSBanner where Trailing == EmptyView {
    init(title: String, message: String? = nil) {
        self.init(title: title, message: message) { EmptyView() }
    }
}

/// A round initial in the person's colour.
struct DSAvatar: View {
    let name: String
    let color: Color
    var size: CGFloat = 32

    var body: some View {
        Text(name.prefix(1).uppercased())
            .font(.system(size: size * 0.42, weight: .semibold, design: .rounded))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(DS.Colors.personTint + 0.04), in: Circle())
            .accessibilityHidden(true)
    }
}

/// A round symbol in an avatar's place, for a group that belongs to no one yet.
struct DSSymbolAvatar: View {
    let systemImage: String
    var size: CGFloat = 32

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.42, weight: .semibold, design: .rounded))
            .foregroundStyle(.secondary)
            .frame(width: size, height: size)
            .background(DS.Colors.fill, in: Circle())
            .accessibilityHidden(true)
    }
}

/// A short message floating over the content with one action, such as "Line deleted · Undo".
struct DSToast: View {
    let message: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: DS.Space.s) {
            Text(message)
                .lineLimit(1)
                .truncationMode(.middle)
            Button(actionTitle, action: action)
                .fontWeight(.semibold)
                .buttonStyle(.borderless)
        }
        .font(.subheadline)
        .padding(.horizontal, DS.Space.m)
        .padding(.vertical, DS.Space.s)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(DS.Colors.fill))
        .accessibilityElement(children: .combine)
        .onAppear {
            // VoiceOver users hear the message, since the toast appears away from where they are.
            AccessibilityNotification.Announcement(message).post()
        }
    }
}

