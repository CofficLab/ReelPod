// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PluginOpenCurrentFileLocation",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "PluginOpenCurrentFileLocation",
            targets: ["PluginOpenCurrentFileLocation"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(path: "../ProviderReelPod")
    ],
    targets: [
        .target(
            name: "PluginOpenCurrentFileLocation",
            dependencies: [
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod")
            ],
            path: "Sources"
        ),
        .testTarget(
            name: "PluginOpenCurrentFileLocationTests",
            dependencies: [
                "PluginOpenCurrentFileLocation",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod"),
            ],
            path: "Tests/PluginOpenCurrentFileLocationTests"
        )
    ]
)
