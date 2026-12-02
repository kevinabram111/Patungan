//
//  ReadingRequestDTO.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// POST /v1/readings body. Keys are camelCase on the wire, so the property names are the keys.
nonisolated struct ReadingRequestDTO: Codable, Hashable, Sendable {
    nonisolated struct Line: Codable, Hashable, Sendable {
        var number: Int
        var sender: String?
        var text: String
    }

    /// Echoed back, so an answer that belongs to an older request can be recognised and dropped.
    var requestId: String
    var lines: [Line]
}

nonisolated extension ReadingRequestDTO {
    init(requestId: String, chatLines: [ChatLine]) {
        self.init(requestId: requestId, lines: chatLines.map { Line(number: $0.number, sender: $0.sender, text: $0.text) })
    }
}
