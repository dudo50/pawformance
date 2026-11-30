// swift-tools-version:5.9
import Foundation
import PackageDescription

/// The Mac App Store build (`scripts/build-appstore.sh` sets `PAWFORMANCE_APPSTORE=1`) leaves Sparkle
/// out entirely: the App Store updates that build, and App Review rejects self-updating apps.
let appStore = ProcessInfo.processInfo.environment["PAWFORMANCE_APPSTORE"] != nil

let package = Package(
    name: "Pawformance",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Pawformance", targets: ["Pawformance"]),
        .library(name: "PawKit", targets: ["PawKit"]),
    ],
    dependencies: appStore ? [] : [
        // In-app updates for the GitHub/Homebrew download.
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.10.0"),
    ],
    targets: [
        // Animals, procedural renderer and system metrics. No UI, fully testable.
        .target(name: "PawKit", path: "Sources/PawKit"),
        // The menu bar app.
        .executableTarget(
            name: "Pawformance",
            dependencies: ["PawKit"] + (appStore ? [] : [.product(name: "Sparkle", package: "Sparkle")]),
            path: "Sources/Pawformance"),
        // Renders the app icon, README GIFs and social preview from the same code the app uses.
        .executableTarget(name: "pawformance-assets", dependencies: ["PawKit"], path: "Sources/AssetRenderer"),
        .testTarget(name: "PawKitTests", dependencies: ["PawKit"], path: "Tests/PawKitTests"),
    ]
)
