// swift-tools-version: 6.2
// Patungan's logic (domain, readers, network and the ViewModel), built as a package so it can be tested with `swift test`.
// The SwiftUI views are app-only, because ArrangementView and the Duo toolbar APIs exist only in the iOS 27.1 SDK.
// The same files live in the app (ai-project-ios); keep both copies in step until the app has its own test target.
// The settings copy the app's: every type is MainActor unless marked nonisolated, as in the Xcode project.
import PackageDescription

let appLikeSettings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "PatunganRemoteReader",
    platforms: [.macOS(.v15), .iOS(.v18)],
    targets: [
        .target(name: "PatunganCore", path: "Patungan", swiftSettings: appLikeSettings),
        .testTarget(
            name: "PatunganCoreTests",
            dependencies: ["PatunganCore"],
            path: "PatunganTests",
            exclude: ["Fixtures/Contract"],   // ContractTests reads these from disk by path.
            swiftSettings: appLikeSettings
        ),
    ]
)
