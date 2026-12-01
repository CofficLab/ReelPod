// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PluginSettings",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(name: "PluginSettings", targets: ["PluginSettings"])
    ],
    dependencies: [
        .package(path: "../ReelPodDomain"),
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(url: "https://github.com/lumi-softworks/LumiSettings.git", from: "1.1.2"),
        .package(path: "../ReelPodSession"),
        .package(path: "../SuperLogKit"),
        .package(url: "https://github.com/lumi-softworks/LumiUI.git", from: "1.18.1")
    ],
    targets: [
        .target(
            name: "PluginSettings",
            dependencies: [
                .product(name: "ReelPodDomain", package: "ReelPodDomain"),
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderSettingView", package: "LumiSettings"),
                .product(name: "ReelPodSession", package: "ReelPodSession"),
                .product(name: "ReelPodSuperLogKit", package: "SuperLogKit"),
                .product(name: "LumiUI", package: "LumiUI"),
            ],
            path: "Sources",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "SettingsPluginTests",
            dependencies: [
                "PluginSettings",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderSettingView", package: "LumiSettings"),
            ],
            path: "Tests/SettingsPluginTests"
        )
    ]
)
