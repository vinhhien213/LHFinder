// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LHFinderKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Core", targets: ["Core"]),
        .library(name: "FileOps", targets: ["FileOps"]),
        .library(name: "ImageTools", targets: ["ImageTools"]),
        .library(name: "PDFTools", targets: ["PDFTools"]),
        .library(name: "SearchKit", targets: ["SearchKit"]),
        .library(name: "CaptureKit", targets: ["CaptureKit"]),
        .library(name: "ProductivityKit", targets: ["ProductivityKit"]),
        .library(name: "MediaTools", targets: ["MediaTools"]),
        .library(name: "Connections", targets: ["Connections"])
    ],
    targets: [
        .target(name: "Core", exclude: ["README.md"]),
        .target(name: "FileOps", dependencies: ["Core"], exclude: ["README.md"]),
        .target(name: "ImageTools", exclude: ["README.md"]),
        .target(name: "PDFTools", exclude: ["README.md"]),
        .target(name: "SearchKit", exclude: ["README.md"]),
        .target(name: "CaptureKit", exclude: ["README.md"]),
        .target(name: "ProductivityKit", exclude: ["README.md"]),
        .target(name: "MediaTools", exclude: ["README.md"]),
        .target(name: "Connections", exclude: ["README.md"]),
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
        .testTarget(name: "FileOpsTests", dependencies: ["FileOps"]),
        .testTarget(name: "ImageToolsTests", dependencies: ["ImageTools"]),
        .testTarget(name: "PDFToolsTests", dependencies: ["PDFTools"]),
        .testTarget(name: "SearchKitTests", dependencies: ["SearchKit"]),
        .testTarget(name: "CaptureKitTests", dependencies: ["CaptureKit"]),
        .testTarget(name: "ProductivityKitTests", dependencies: ["ProductivityKit"]),
        .testTarget(name: "MediaToolsTests", dependencies: ["MediaTools"]),
        .testTarget(name: "ConnectionsTests", dependencies: ["Connections"])
    ]
)
