// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ProviderStorage",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v17),
        .visionOS(.v2),
    ],
    products: [
        .library(name: "ReelPodProviderStorage", targets: ["ReelPodProviderStorage"]),
    ],
    dependencies: [
        .package(path: "../KitEventObservation"),
    ],
    targets: [
        .target(name: "ReelPodProviderStorage", dependencies: [
            .product(name: "KitEventObservation", package: "KitEventObservation"),
        ], path: ".",
            exclude: ["README.md", "Tests"],
            sources: ["Sources/ProviderStorage"],
            resources: [.process("Resources")]),
        .testTarget(
            name: "ProviderStorageTests",
            dependencies: ["ReelPodProviderStorage"],
            path: "Tests",
            exclude: ["TestPlan.md"]
        ),
    ],
    swiftLanguageModes: [.v5]
)
