// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Pawformance",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Pawformance", targets: ["Pawformance"]),
        .library(name: "PawKit", targets: ["PawKit"]),
    ],
    targets: [
        // Animals, procedural renderer and system metrics. No UI, fully testable.
        .target(name: "PawKit", path: "Sources/PawKit"),
        // The menu bar app.
        .executableTarget(name: "Pawformance", dependencies: ["PawKit"], path: "Sources/Pawformance"),
        // Renders the app icon, README GIFs and social preview from the same code the app uses.
        .executableTarget(name: "pawformance-assets", dependencies: ["PawKit"], path: "Sources/AssetRenderer"),
        .testTarget(name: "PawKitTests", dependencies: ["PawKit"], path: "Tests/PawKitTests"),
    ]
)
