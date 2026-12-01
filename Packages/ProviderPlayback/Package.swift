// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ProviderPlayback",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(name: "ProviderPlayback", targets: ["ProviderPlayback"])
    ],
    dependencies: [
        .package(path: "../ReelPodDomain"),
    ],
    targets: [
        .target(
            name: "ProviderPlayback",
            dependencies: [
                .product(name: "ReelPodDomain", package: "ReelPodDomain"),
            ]
        ),
        .testTarget(
            name: "ProviderPlaybackTests",
            dependencies: ["ProviderPlayback"]
        ),
    ]
)
