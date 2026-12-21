// swift-tools-version: 6.2
// Darc — Low-RAM, Highly Customizable Native macOS 26 Tahoe Browser
// Zero third-party dependencies. Compatible with Xcode 26.2+ (Swift 6.2/6.3) and Xcode 27 (Swift 6.4).

import PackageDescription

let package = Package(
    name: "Darc",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .executable(name: "Darc", targets: ["DarcApp"]),
        .library(name: "DarcCore", targets: ["DarcCore"])
    ],
    targets: [
        .target(
            name: "DarcCore",
            path: "Sources/DarcCore"
        ),
        .executableTarget(
            name: "DarcApp",
            dependencies: ["DarcCore"],
            path: "Sources/DarcApp",
            resources: [
                .copy("Resources")
            ]
        ),
        .testTarget(
            name: "DarcCoreTests",
            dependencies: ["DarcCore"],
            path: "Tests/DarcCoreTests"
        )
    ]
)
