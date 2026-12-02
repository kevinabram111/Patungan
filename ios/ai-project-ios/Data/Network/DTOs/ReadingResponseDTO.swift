//
//  ReadingResponseDTO.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// POST /v1/readings answer.
nonisolated struct ReadingResponseDTO: Codable, Hashable, Sendable {
    var requestId: String
    var lines: [LineReadingDTO]
    var model: String
    var promptVersion: String
    var durationMs: Int
}

nonisolated struct LineReadingDTO: Codable, Hashable, Sendable {
    var line: Int
    var items: [ItemReadingDTO]
    var cancels: [String]
    var sameAs: String?
}

nonisolated struct ItemReadingDTO: Codable, Hashable, Sendable {
    var name: String
    var quantity: Int
    var priceText: String?
    var priceIsForAllUnits: Bool
    var forNames: [String]
}

/// GET or POST failure body: {"error": {"code", "message", "retryable"}}.
nonisolated struct ErrorEnvelopeDTO: Codable, Hashable, Sendable {
    nonisolated struct Body: Codable, Hashable, Sendable {
        var code: String
        var message: String
        var retryable: Bool
    }

    var error: Body
}

nonisolated extension ReadingResponseDTO {
    /// One reading per requested line, in request order.
    /// The server already cleans its answer, so this is the app's own guard:
    /// - Lines the server skipped read as empty.
    /// - Lines nobody asked about are dropped.
    /// - The first copy of a repeated line wins.
    /// - Blank names are dropped, empty strings become nil and quantities are at least 1.
    func reading(for chatLines: [ChatLine]) -> ChatReading {
        var byLine: [Int: LineReadingDTO] = [:]
        for line in lines where byLine[line.line] == nil {
            byLine[line.line] = line
        }
        return ChatReading(lines: chatLines.map { chatLine in
            guard let dto = byLine[chatLine.number] else { return .empty(line: chatLine.number) }
            return LineReading(
                line: chatLine.number,
                items: dto.items.compactMap(\.domain),
                cancels: dto.cancels.compactMap(\.nonBlank),
                sameAs: dto.sameAs?.nonBlank
            )
        })
    }
}

nonisolated extension ItemReadingDTO {
    fileprivate var domain: ItemReading? {
        guard let name = name.nonBlank else { return nil }
        return ItemReading(
            name: name,
            quantity: max(1, quantity),
            priceText: priceText?.nonBlank,
            priceIsForAllUnits: priceIsForAllUnits,
            forNames: forNames.compactMap(\.nonBlank)
        )
    }
}

nonisolated extension String {
    fileprivate var nonBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
