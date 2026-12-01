// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ReelPodSession",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "ReelPodSession",
            targets: ["ReelPodSession"]
        )
    ],
    dependencies: [
        .package(path: "../ReelPodDomain"),
        .package(path: "../SuperLogKit"),
        .package(url: "https://github.com/tylerjonesio/vlckit-spm", from: "3.6.0")
    ],
    targets: [
        .target(
            name: "ReelPodSession",
            dependencies: [
                .product(name: "ReelPodDomain", package: "ReelPodDomain"),
                .product(name: "ReelPodSuperLogKit", package: "SuperLogKit"),
                .product(name: "VLCKitSPM", package: "vlckit-spm")
            ],
            path: "Sources",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "ReelPodSessionTests",
            dependencies: ["ReelPodSession"],
            path: "Tests/ReelPodSessionTests"
        )
    ]
)
