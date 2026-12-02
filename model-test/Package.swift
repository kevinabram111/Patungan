// swift-tools-version: 6.0
// Patungan model test: runs the 15 sample chats through Apple's on-device model,
// on this Mac (`swift run harness run`) and in any simulator (`xcodebuild test`, or Product > Test in Xcode).
import PackageDescription

let package = Package(
    name: "PatunganModelTest",
    platforms: [.macOS("27.0"), .iOS("27.0")],
    targets: [
        .target(name: "ModelHarness"),
        .executableTarget(name: "harness", dependencies: ["ModelHarness"]),
        .testTarget(name: "ModelHarnessTests", dependencies: ["ModelHarness"]),
    ]
)
