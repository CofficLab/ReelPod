// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PluginRepository",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(name: "PluginRepository", targets: ["PluginRepository"])
    ],
    dependencies: [
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(url: "https://github.com/lumi-softworks/LumiUI.git", from: "1.18.1"),
        .package(path: "../ProviderReelPod"),
        .package(url: "https://github.com/lumi-softworks/LumiSettings.git", from: "1.1.2"),
        .package(path: "../SuperLogKit")
    ],
    targets: [
        .target(
            name: "PluginRepository",
            dependencies: [
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "LumiUI", package: "LumiUI"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod"),
                .product(name: "ProviderSettingView", package: "LumiSettings"),
                .product(name: "ReelPodSuperLogKit", package: "SuperLogKit")
            ],
            path: "Sources",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "RepositoryPluginTests",
            dependencies: ["PluginRepository"],
            path: "Tests/RepositoryPluginTests"
        )
    ]
)
