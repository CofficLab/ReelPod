// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PluginSettingsToolbar",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "PluginSettingsToolbar",
            targets: ["PluginSettingsToolbar"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(url: "https://github.com/lumi-softworks/LumiUI.git", from: "1.18.1"),
        .package(path: "../ProviderReelPod")
    ],
    targets: [
        .target(
            name: "PluginSettingsToolbar",
            dependencies: [
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "LumiUI", package: "LumiUI"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod")
            ],
            path: "Sources"
        ),
        .testTarget(
            name: "PluginSettingsToolbarTests",
            dependencies: [
                "PluginSettingsToolbar",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod"),
            ],
            path: "Tests/PluginSettingsToolbarTests"
        )
    ]
)
