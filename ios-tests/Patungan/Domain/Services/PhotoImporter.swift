//
//  PhotoImporter.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import Foundation

/// Decides what a scanned photo shows, a chat screenshot or a receipt, and adds it to the chat text.
///
/// Both end up as plain chat text, so the readers, the resolver and the split need nothing new:
/// - A chat screenshot's messages go at the end of the chat, skipping lines it already ends with; a one-to-one chat names the other person from its header.
/// - A receipt goes at the top under "Struk", so the orders below can claim its items.
nonisolated enum PhotoImporter {
    nonisolated enum Kind: Hashable, Sendable {
        case chat
        case receipt
    }

    static func kind(of rows: [TextRow]) -> Kind {
        ScreenshotChatParser.looksLikeChat(rows) ? .chat : .receipt
    }

    /// Returns the chat with the photo's content added, or nil when the photo has neither messages nor receipt items.
    static func add(_ texts: [RecognizedText], to chat: String) -> String? {
        let rows = TextRow.rows(from: texts)
        switch kind(of: rows) {
        case .chat:
            let lines = ScreenshotChatParser.chatLines(from: texts)
            return lines.isEmpty ? nil : ScreenshotChatParser.append(lines, to: chat)
        case .receipt:
            let receipt = ReceiptParser.parse(rows.map(\.text))
            return receipt.isEmpty ? nil : ReceiptParser.insert(receipt, into: chat)
        }
    }
}
