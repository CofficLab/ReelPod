// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ReelPodCoreKit",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "ReelPodCoreKit",
            targets: ["ReelPodCoreKit"]
        )
    ],
    targets: [
        .target(
            name: "ReelPodCoreKit",
            dependencies: [],
            path: "Sources",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "ReelPodCoreKitTests",
            dependencies: ["ReelPodCoreKit"],
            path: "Tests/ReelPodCoreKitTests"
        )
    ]
)
