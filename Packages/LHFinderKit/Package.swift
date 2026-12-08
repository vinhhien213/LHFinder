// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LHFinderKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Core", targets: ["Core"]),
        .library(name: "FileOps", targets: ["FileOps"])
    ],
    targets: [
        .target(name: "Core", exclude: ["README.md"]),
        .target(name: "FileOps", exclude: ["README.md"]),
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
        .testTarget(name: "FileOpsTests", dependencies: ["FileOps"])
    ]
)
