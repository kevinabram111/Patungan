//
//  ReadingTexts.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// The words the UI uses for readers, sources and failures.
extension ReadSource {
    var label: String {
        switch self {
        case .server(let model): return "Read by \(Self.displayName(for: model)) on your Mac"
        case .onDevice: return "Read on this iPhone"
        case .rules: return "Read by the rule-based parser"
        case .dummy: return "Dummy data: recorded Sahabat-AI readings"
        }
    }

    static func displayName(for model: String) -> String {
        model.lowercased().contains("sahabat") ? "Sahabat-AI" : model
    }
}

extension UnavailableReason {
    var explanation: String {
        switch self {
        case .macUnreachable: return "The Mac can't be reached."
        case .localNetworkDenied: return "Local Network access is off for Patungan in Settings."
        case .networkError(let code): return "A network error stopped the read (code \(code))."
        case .modelNotRunning: return "The backend is up, but Ollama isn't running."
        case .modelNotInstalled: return "The model isn't installed on the Mac."
        case .timedOut: return "The model took too long to answer."
        case .badOutput: return "The answer couldn't be used."
        case .incompatibleServer(let version): return "The backend speaks a different version (\(version))."
        case .unauthorized: return "The backend rejected the app's token."
        case .serverError(let code): return "The backend reported an error (\(code))."
        }
    }

    /// The short banner title, e.g. "Mac offline".
    var shortTitle: String {
        switch self {
        case .macUnreachable, .localNetworkDenied, .networkError: return "Mac offline"
        case .modelNotRunning, .modelNotInstalled: return "Model not running"
        case .timedOut: return "Mac too slow"
        case .badOutput, .serverError, .incompatibleServer, .unauthorized: return "Mac reader failed"
        }
    }
}

extension BillSplitViewModel.ReaderStatus {
    var title: String {
        switch self {
        case .dummy(let scenario): return scenario == .normal ? "Dummy data" : "Dummy · \(scenario.title)"
        case .checking: return "Checking the Mac…"
        case .server(let model): return "\(ReadSource.displayName(for: model)) · Mac"
        case .serverNotReady: return "Mac · model not ready"
        case .offline(let reason): return reason.shortTitle
        }
    }

    var systemImage: String {
        switch self {
        case .dummy: return "shippingbox"
        case .checking: return "hourglass"
        case .server: return "desktopcomputer"
        case .serverNotReady: return "exclamationmark.triangle"
        case .offline: return "wifi.slash"
        }
    }
}

extension LineStatus {
    var systemImage: String {
        switch self {
        case .parsed: return "checkmark.circle.fill"
        case .fee: return "percent"
        case .menu: return "list.bullet"
        case .ignored: return "minus.circle"
        case .unclear: return "exclamationmark.circle.fill"
        case .edited: return "pencil.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .parsed, .fee, .edited: return .secondary
        case .menu, .ignored: return Color.secondary.opacity(0.5)
        case .unclear: return DS.Colors.attention
        }
    }

    var accessibilityName: String {
        switch self {
        case .parsed: return "Read"
        case .fee: return "Fee"
        case .menu: return "Menu line"
        case .ignored: return "Ignored"
        case .unclear(let reason): return reason
        case .edited: return "Changed in the split"
        }
    }
}
