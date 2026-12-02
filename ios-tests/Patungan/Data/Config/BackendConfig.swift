//
//  BackendConfig.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// Where the backend lives and how long to wait for it.
/// Simulator: the Mac's own localhost. Real iPhone: the Mac's LAN IP, from an xcconfig through Info.plist.
nonisolated struct BackendConfig: Hashable, Sendable {
    var baseURL: URL
    var apiToken: String?
    /// The backend gives up on the model after 45 s; the app waits longer so the server's own error arrives first.
    var readTimeout: TimeInterval = 60
    /// Health is checked before each read, so a sleeping Mac or a wrong IP falls back in seconds, not after a minute.
    var healthTimeout: TimeInterval = 3
    /// Must match `schemaVersion` from GET /v1/health.
    var schemaVersion = 1
    /// Same limits as the backend, checked here so an oversized chat is never sent.
    var maxLines = 80
    var maxCharacters = 12_000

    static let localhost = BackendConfig(baseURL: URL(string: "http://127.0.0.1:8000")!)

    /// Reads `BackendURL` and `BackendAPIToken` from Info.plist (filled from an xcconfig). nil when no URL is set.
    static func fromInfoPlist(_ bundle: Bundle = .main) -> BackendConfig? {
        guard let raw = bundle.object(forInfoDictionaryKey: "BackendURL") as? String,
              let url = URL(string: raw.trimmingCharacters(in: .whitespaces)),
              url.scheme != nil, url.host() != nil
        else { return nil }
        let token = (bundle.object(forInfoDictionaryKey: "BackendAPIToken") as? String)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .flatMap { $0.isEmpty ? nil : $0 }
        return BackendConfig(baseURL: url, apiToken: token)
    }
}
