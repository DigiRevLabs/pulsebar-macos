// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "PulseBar",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "PulseBar", targets: ["PulseBar"]),
        .library(name: "PulseCore", targets: ["PulseCore"])
    ],
    targets: [
        .target(
            name: "PulseCore",
            path: "Sources/PulseCore"
        ),
        .executableTarget(
            name: "PulseBar",
            dependencies: ["PulseCore"],
            path: "Sources/PulseBar"
        ),
        .testTarget(
            name: "PulseCoreTests",
            dependencies: ["PulseCore"],
            path: "Tests/PulseCoreTests"
        )
    ]
)

