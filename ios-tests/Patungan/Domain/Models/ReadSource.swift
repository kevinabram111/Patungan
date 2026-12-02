//
//  ReadSource.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// Which reader produced a reading. The UI always names it, e.g. "Read by Sahabat-AI on Kevin's Mac".
nonisolated enum ReadSource: Hashable, Sendable {
    case server(model: String)
    case onDevice
    case rules
    /// Recorded readings bundled with the app, for building the UI without the Mac.
    case dummy
}
