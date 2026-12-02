//
//  ChatLine.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// One chat line after ChatPreprocessor: numbered, with the sender split off ("Budi: aku geprek" -> sender "Budi").
nonisolated struct ChatLine: Hashable, Sendable {
    var number: Int
    /// nil when the line has no "Name:" prefix, e.g. a pasted receipt line.
    var sender: String?
    var text: String
}
