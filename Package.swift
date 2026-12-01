// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "YouTubeFloat",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "YouTubeFloat", targets: ["YouTubeFloat"]),
    ],
    targets: [
        .target(name: "YouTubeFloatCore"),
        .executableTarget(
            name: "YouTubeFloat",
            dependencies: ["YouTubeFloatCore"]
        ),
        .testTarget(
            name: "YouTubeFloatCoreTests",
            dependencies: ["YouTubeFloatCore"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
