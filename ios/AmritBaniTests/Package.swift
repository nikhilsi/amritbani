// swift-tools-version: 6.0
// Tests for AmritBani's data models and reader rules (spec 7). The sources are the app's own files,
// linked in at Sources/AmritBaniCore, so the app and the tests compile the same code, as GitaVani's
// ChantScorerTests do.
// Run: cd ios/AmritBaniTests && swift test   (the decode tests need data/app built first)
import PackageDescription

let package = Package(
    name: "AmritBaniTests",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "AmritBaniCore", path: "Sources/AmritBaniCore"),
        .testTarget(name: "AmritBaniCoreTests", dependencies: ["AmritBaniCore"], path: "Tests/AmritBaniCoreTests"),
    ]
)
