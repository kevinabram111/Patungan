//
//  AppDependencies.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// The composition root: builds the reader chain for the current reader setting, and holds the photo text scanner.
nonisolated struct AppDependencies: Sendable {
    var backend: BackendConfig
    var session: URLSession = .shared
    /// Reads chat screenshots and receipt photos; tests swap in a fake.
    var textScanner: any PhotoTextScanning = VisionTextScanner()

    /// Reads the backend address from Info.plist, and uses the Mac's localhost when none is set (the simulator).
    static var live: AppDependencies {
        AppDependencies(backend: BackendConfig.fromInfoPlist() ?? .localhost)
    }

    func remoteReader() -> RemoteChatReader {
        RemoteChatReader(client: APIClient(config: backend, session: session))
    }

    /// The readers, in the order they are tried.
    func makeReader(for settings: ReaderSettings) -> any ChatReader {
        switch settings.mode {
        case .backend:
            return FallbackChatReader(readers: [remoteReader(), RuleBasedChatReader()])
        case .dummy:
            switch settings.scenario {
            case .normal:
                return FallbackChatReader(readers: [MockChatReader(), RuleBasedChatReader()])
            case .slow:
                return FallbackChatReader(readers: [MockChatReader(delay: .seconds(4)), RuleBasedChatReader()])
            case .macOffline:
                return FallbackChatReader(readers: [MockChatReader(failure: .macUnreachable), RuleBasedChatReader()])
            case .allFail:
                return FallbackChatReader(readers: [MockChatReader(failure: .macUnreachable),
                                                    UnavailableChatReader(reason: .badOutput)])
            }
        }
    }
}
