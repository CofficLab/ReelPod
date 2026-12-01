// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ReelPodDomain",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "ReelPodDomain",
            targets: ["ReelPodDomain"]
        )
    ],
    targets: [
        .target(
            name: "ReelPodDomain",
            path: "Sources",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "ReelPodDomainTests",
            dependencies: ["ReelPodDomain"],
            path: "Tests/ReelPodDomainTests"
        )
    ]
)
