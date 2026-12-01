// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PluginReelPodStorage",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(name: "PluginReelPodStorage", targets: ["PluginReelPodStorage"])
    ],
    dependencies: [
        .package(url: "https://github.com/lumi-softworks/LumiProviders.git", from: "1.26.0"),
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(path: "../ProviderStorage"),
    ],
    targets: [
        .target(
            name: "PluginReelPodStorage",
            dependencies: [
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderStorage", package: "LumiProviders"),
                .product(name: "ReelPodProviderStorage", package: "ProviderStorage"),
            ],
            path: "Sources"
        ),
        .testTarget(
            name: "PluginReelPodStorageTests",
            dependencies: [
                "PluginReelPodStorage",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderStorage", package: "LumiProviders"),
            ],
            path: "Tests/PluginReelPodStorageTests"
        )
    ]
)
