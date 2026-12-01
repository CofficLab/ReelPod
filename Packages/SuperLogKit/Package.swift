// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ReelPodSuperLogKit",
    platforms: [
        .macOS(.v15),
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "ReelPodSuperLogKit",
            targets: ["ReelPodSuperLogKit"]
        )
    ],
    targets: [
        .target(
            name: "ReelPodSuperLogKit",
            path: "Sources"
        ),
        .testTarget(
            name: "SuperLogKitTests",
            dependencies: ["ReelPodSuperLogKit"],
            path: "Tests"
        )
    ],
    swiftLanguageModes: [.v5]
)
