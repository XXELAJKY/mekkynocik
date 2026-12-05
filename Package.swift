// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Mekkynocik",
    platforms: [.macOS(.v14)],
    dependencies: [
        // Speech recognition (MIT), pinned to an exact release.
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", exact: "1.1.1"),
    ],
    targets: [
        .target(name: "NotchCore"),
        .executableTarget(name: "Mekkynocik", dependencies: [
            "NotchCore",
            .product(name: "WhisperKit", package: "argmax-oss-swift"),
        ]),
        .testTarget(name: "NotchCoreTests", dependencies: ["NotchCore"]),
    ]
)
