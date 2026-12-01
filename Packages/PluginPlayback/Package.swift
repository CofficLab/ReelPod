// swift-tools-version: 6.0
import PackageDescription
import Foundation

// Vendored FFmpeg dylibs live inside the sibling PluginHEVCDecoder package.
// Test bundles link them transitively, so they need this directory on the
// dyld search path when run via `swift test`.
let ffmpegDylibsDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appendingPathComponent("PluginHEVCDecoder/Sources/FFmpegC/dylibs")
    .path

// libavfilter / libmpv and friends come from the sibling MPVKit package.
let mpvDylibsDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appendingPathComponent("MPVKit/Sources/MPVC/dylibs")
    .path

let package = Package(
    name: "PluginPlayback",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(name: "PluginPlayback", targets: ["PluginPlayback"])
    ],
    dependencies: [
        .package(path: "../ReelPodCoreKit"),
        .package(path: "../ReelPodDomain"),
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(path: "../ProviderPlayback"),
        .package(path: "../ProviderReelPod"),
        .package(path: "../ReelPodSession"),
        .package(path: "../SuperLogKit"),
        .package(path: "../PluginHEVCDecoder"),
    ],
    targets: [
        .target(
            name: "PluginPlayback",
            dependencies: [
                "ReelPodCoreKit",
                "ReelPodDomain",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod"),
                "ReelPodSession",
                .product(name: "ReelPodSuperLogKit", package: "SuperLogKit"),
                .product(name: "PluginHEVCDecoder", package: "PluginHEVCDecoder"),
            ],
            path: "Sources",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "PlaybackPluginTests",
            dependencies: [
                "PluginPlayback",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderPlayback", package: "ProviderPlayback"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod"),
                .product(name: "ReelPodDomain", package: "ReelPodDomain"),
            ],
            path: "Tests/PlaybackPluginTests",
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-rpath", "-Xlinker", ffmpegDylibsDir,
                    "-Xlinker", "-rpath", "-Xlinker", mpvDylibsDir
                ], .when(platforms: [.macOS]))
            ]
        )
    ]
)
