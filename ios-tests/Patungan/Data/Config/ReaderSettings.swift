//
//  ReaderSettings.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// Where readings come from: the bundled dummy data, or the backend on the Mac.
nonisolated enum ReaderMode: String, CaseIterable, Identifiable, Hashable, Sendable {
    case dummy
    case backend

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dummy: return "Dummy data"
        case .backend: return "Mac backend"
        }
    }
}

/// What the dummy reader pretends, so each loading and error state can be checked without breaking anything.
nonisolated enum DummyScenario: String, CaseIterable, Identifiable, Hashable, Sendable {
    case normal
    case slow
    case macOffline
    case allFail

    var id: String { rawValue }

    var title: String {
        switch self {
        case .normal: return "Normal"
        case .slow: return "Slow (4 s)"
        case .macOffline: return "Mac offline"
        case .allFail: return "Every reader fails"
        }
    }
}

/// The reader toggle, saved between launches.
nonisolated struct ReaderSettings: Hashable, Sendable {
    var mode: ReaderMode = .dummy
    var scenario: DummyScenario = .normal

    private static let modeKey = "reader.mode"
    private static let scenarioKey = "reader.dummyScenario"

    static func load(from defaults: UserDefaults) -> ReaderSettings {
        var settings = ReaderSettings()
        if let raw = defaults.string(forKey: modeKey), let mode = ReaderMode(rawValue: raw) {
            settings.mode = mode
        }
        if let raw = defaults.string(forKey: scenarioKey), let scenario = DummyScenario(rawValue: raw) {
            settings.scenario = scenario
        }
        return settings
    }

    func save(to defaults: UserDefaults) {
        defaults.set(mode.rawValue, forKey: Self.modeKey)
        defaults.set(scenario.rawValue, forKey: Self.scenarioKey)
    }
}
