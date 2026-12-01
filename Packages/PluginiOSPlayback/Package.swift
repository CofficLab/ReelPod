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
    name: "PluginiOSPlayback",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(name: "PluginiOSPlayback", targets: ["PluginiOSPlayback"])
    ],
    dependencies: [
        .package(path: "../ReelPodCoreKit"),
        .package(path: "../ReelPodDomain"),
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(path: "../ProviderReelPod"),
        .package(path: "../ReelPodSession"),
        .package(path: "../SuperLogKit"),
        // Pulled in to route HEVC (`hev1`/`hvc1`) MP4 streams through the
        // VideoToolbox-based decoder on iOS, bypassing AVPlayer's codec-tag
        // limitation (err=-12785). macOS-only files inside HEVCDecoderPlugin
        // are guarded with `#if os(macOS)` so this import is safe on iOS.
        .package(path: "../PluginHEVCDecoder"),
    ],
    targets: [
        .target(
            name: "PluginiOSPlayback",
            dependencies: [
                "ReelPodCoreKit",
                "ReelPodDomain",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod"),
                "ReelPodSession",
                .product(name: "ReelPodSuperLogKit", package: "SuperLogKit"),
                .product(name: "PluginHEVCDecoder", package: "PluginHEVCDecoder"),
            ],
            path: "Sources/iOSPlaybackPlugin"
        ),
        .testTarget(
            name: "iOSPlaybackPluginTests",
            dependencies: ["PluginiOSPlayback"],
            path: "Tests/iOSPlaybackPluginTests",
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-rpath", "-Xlinker", ffmpegDylibsDir,
                    "-Xlinker", "-rpath", "-Xlinker", mpvDylibsDir
                ], .when(platforms: [.macOS]))
            ]
        )
    ]
)
