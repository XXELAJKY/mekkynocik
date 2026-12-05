// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Mekkynocik",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "NotchCore"),
        .executableTarget(name: "Mekkynocik", dependencies: ["NotchCore"]),
        .testTarget(name: "NotchCoreTests", dependencies: ["NotchCore"]),
    ]
)
