//
//  Endpoints.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// One HTTP call and the type its answer decodes to.
nonisolated struct Endpoint<Response: Decodable & Sendable>: Sendable {
    var method: String
    /// Relative to BackendConfig.baseURL, without a leading slash.
    var path: String
    var body: Data?
    var timeout: TimeInterval
}

nonisolated enum Endpoints {
    static func health(_ config: BackendConfig) -> Endpoint<HealthDTO> {
        Endpoint(method: "GET", path: "v1/health", body: nil, timeout: config.healthTimeout)
    }

    static func readings(_ request: ReadingRequestDTO, _ config: BackendConfig) throws -> Endpoint<ReadingResponseDTO> {
        Endpoint(method: "POST", path: "v1/readings", body: try JSONEncoder().encode(request), timeout: config.readTimeout)
    }
}
