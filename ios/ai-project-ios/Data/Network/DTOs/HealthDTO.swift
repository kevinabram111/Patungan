//
//  HealthDTO.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// GET /v1/health. Always 200; `modelReady` and `detail` say whether reads will work.
nonisolated struct HealthDTO: Codable, Hashable, Sendable {
    var status: String
    var model: String
    var modelReady: Bool
    var promptVersion: String
    var schemaVersion: Int
    /// How the server reaches the model; nil until its first echo check.
    var rawMode: Bool?
    var detail: String?
}
