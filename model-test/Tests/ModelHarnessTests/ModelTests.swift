import Foundation
import Testing
import ModelHarness

/// Runs the whole model test on whatever destination is selected (My Mac, iPhone Duo, ...)
/// and writes the results next to Package.swift in results/.
@Test(.timeLimit(.minutes(20)))
func modelTestOnThisDestination() async throws {
    let check = await availabilityReport()
    let report = await runAllChats()

    let label = "\(destinationLabel())-\(instructionsVersion)"
    let results = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // ModelHarnessTests
        .deletingLastPathComponent()   // Tests
        .deletingLastPathComponent()   // package root
        .appendingPathComponent("results")
    try FileManager.default.createDirectory(at: results, withIntermediateDirectories: true)
    try check.write(to: results.appendingPathComponent("check-\(label).txt"), atomically: true, encoding: .utf8)
    try report.write(to: results.appendingPathComponent("\(label).json"), atomically: true, encoding: .utf8)

    print("<<<CHECK\n\(check)\nCHECK>>>")
    print("<<<JSON\n\(report)\nJSON>>>")
}

/// "mac" on macOS, otherwise the simulator's device name, e.g. "sim-iphone-duo".
func destinationLabel() -> String {
    #if os(macOS)
    return "mac"
    #else
    let name = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? "device"
    let slug = name.lowercased().map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
    return "sim-\(slug)"
    #endif
}
