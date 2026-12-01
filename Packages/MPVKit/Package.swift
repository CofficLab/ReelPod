// swift-tools-version: 5.7
import PackageDescription
import Foundation

// Compute absolute paths to the vendored libmpv dylibs.
// libmpv + its transitive non-FFmpeg dependencies are vendored in
// Sources/MPVC/dylibs (see Scripts/build-mpv-dylibs.sh). FFmpeg libraries
// that libmpv depends on are shared with FFmpegC and are NOT re-linked here;
// they are resolved at runtime via @rpath from the FFmpegC set.
// We glob the directory so the linked set stays in sync with whatever the
// build script vendored — no hard-coded list to keep up to date.
let mpvDylibsDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .appendingPathComponent("Sources/MPVC/dylibs")

let mpvDylibs: [String] = (try? FileManager.default
    .contentsOfDirectory(atPath: mpvDylibsDir.path))?
    .filter { $0.hasSuffix(".dylib") }
    .map { mpvDylibsDir.appendingPathComponent($0).path } ?? []

let package = Package(
    name: "ReelPodMPVKit",
    platforms: [.macOS("15.0")],
    products: [
        .library(name: "MPVC", targets: ["MPVC"]),
        .library(name: "ReelPodMPVKit", targets: ["ReelPodMPVKit"]),
    ],

    dependencies: [
        .package(path: "../SuperLogKit"),
    ],

    targets: [
        .target(
            name: "MPVC",
            path: "Sources/MPVC",
            exclude: [],
            sources: nil,
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("include"),
            ],
            // Keep the native libmpv link inputs on the C target that exposes
            // the symbols. Xcode Cloud has historically propagated C-target
            // linker settings more reliably through nested local packages.
            linkerSettings: [
                .unsafeFlags(mpvDylibs, .when(platforms: [.macOS])),
            ]
        ),
        .target(
            name: "ReelPodMPVKit",
            dependencies: ["MPVC", .product(name: "ReelPodSuperLogKit", package: "SuperLogKit")],
            path: "Sources/MPVKit",
        ),
    ]
)
