// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PluginVideoLibrary",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(name: "PluginVideoLibrary", targets: ["PluginVideoLibrary"])
    ],
    dependencies: [
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(path: "../ProviderReelPod"),
        .package(path: "../SuperLogKit")
    ],
    targets: [
        .target(
            name: "PluginVideoLibrary",
            dependencies: [
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod"),
                .product(name: "ReelPodSuperLogKit", package: "SuperLogKit")
            ],
            path: "Sources/VideoLibraryPlugin",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "PluginVideoLibraryTests",
            dependencies: [
                "PluginVideoLibrary",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod"),
            ],
            path: "Tests/PluginVideoLibraryTests"
        )
    ]
)
