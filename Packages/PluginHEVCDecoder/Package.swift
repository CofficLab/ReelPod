// swift-tools-version: 6.0
import PackageDescription
import Foundation

// Compute absolute path to vendored FFmpeg dylibs.
// We use direct paths to each dylib because Apple's linker (ld64) does not
// support the GNU ld `-l:filename.dylib` syntax.
let ffmpegDylibsDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .appendingPathComponent("Sources/FFmpegC/dylibs")

// libavfilter / libmpv and friends come from the sibling MPVKit package.
let mpvDylibsDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appendingPathComponent("MPVKit/Sources/MPVC/dylibs")

let ffmpegDylibs: [String] = [
    "libavcodec.62.28.102.dylib",
    "libavformat.62.12.102.dylib",
    "libavutil.60.26.102.dylib",
    "libswscale.9.5.102.dylib",
    "libswresample.6.3.102.dylib",
    "libvpx.12.dylib",
    "libdav1d.7.dylib",
    "libmp3lame.0.dylib",
    "libopus.0.dylib",
    "libSvtAv1Enc.4.2.0.dylib",
    "libx264.165.dylib",
    "libx265.216.dylib",
    "libssl.3.dylib",
    "libcrypto.3.dylib",
    "libmpg123.0.dylib",
].map { ffmpegDylibsDir.appendingPathComponent($0).path }

let package = Package(
    name: "PluginHEVCDecoder",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(name: "PluginHEVCDecoder", targets: ["PluginHEVCDecoder"])
    ],
    dependencies: [
        .package(path: "../ReelPodCoreKit"),
        .package(path: "../ReelPodDomain"),
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(path: "../ProviderReelPod"),
        .package(path: "../ReelPodSession"),
        .package(path: "../SuperLogKit"),
        .package(path: "../MPVKit")
    ],
    targets: [
        // FFmpegC: vendored FFmpeg headers + dylibs for macOS.
        // Headers are real files (not symlinks) copied from Homebrew.
        // Dylibs are vendored in Sources/FFmpegC/dylibs/ and linked via
        // direct absolute paths (Apple's linker doesn't support -l: syntax).
        // This replaces the Phase 1 symlink approach which broke on
        // Xcode Cloud (no Homebrew).
        .target(
            name: "FFmpegC",
            path: "Sources/FFmpegC",
            sources: ["shim.c"],
            publicHeadersPath: "include",
            linkerSettings: [
                .unsafeFlags(ffmpegDylibs, .when(platforms: [.macOS]))
            ]
        ),
        .target(
            name: "PluginHEVCDecoder",
            dependencies: [
                // FFmpegC + MPVKit are macOS only; iOS uses pure AVFoundation/VideoToolbox.
                .target(name: "FFmpegC", condition: .when(platforms: [.macOS])),
                .product(name: "ReelPodMPVKit", package: "MPVKit", condition: .when(platforms: [.macOS])),
                "ReelPodCoreKit",
                "ReelPodDomain",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderReelPod", package: "ProviderReelPod"),
                "ReelPodSession",
                .product(name: "ReelPodSuperLogKit", package: "SuperLogKit")
            ],
            path: "Sources/HEVCDecoderPlugin",
            resources: [
                .process("Rendering/MetalShader.metal")
            ]
        ),
        .testTarget(
            name: "HEVCDecoderPluginTests",
            dependencies: ["PluginHEVCDecoder"],
            path: "Tests/HEVCDecoderPluginTests",
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-rpath", "-Xlinker", ffmpegDylibsDir.path,
                    "-Xlinker", "-rpath", "-Xlinker", mpvDylibsDir.path
                ], .when(platforms: [.macOS]))
            ]
        )
    ]
)
