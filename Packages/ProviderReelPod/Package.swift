// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ProviderReelPod",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(name: "ProviderReelPod", targets: ["ProviderReelPod"])
    ],
    dependencies: [
        .package(url: "https://github.com/lumi-softworks/LumiProviders.git", from: "1.26.0"),
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(path: "../ProviderPlayback"),
        .package(path: "../ReelPodDomain"),
    ],
    targets: [
        .target(
            name: "ProviderReelPod",
            dependencies: [
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderPlayback", package: "ProviderPlayback"),
                .product(name: "ProviderStorage", package: "LumiProviders")
            ],
            path: "Sources/ProviderReelPod"
        ),
        .testTarget(
            name: "ProviderReelPodTests",
            dependencies: [
                "ProviderReelPod",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderPlayback", package: "ProviderPlayback"),
                .product(name: "ProviderStorage", package: "LumiProviders"),
                .product(name: "ReelPodDomain", package: "ReelPodDomain"),
            ]
        )
    ]
)
