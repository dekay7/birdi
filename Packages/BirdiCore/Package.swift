// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BirdiCore",
    platforms: [
        .iOS(.v26),
        .macOS(.v26),
        .watchOS(.v26),
    ],
    products: [
        .library(name: "BirdiCore", targets: ["BirdiCore"]),
    ],
    targets: [
        .target(name: "BirdiCore"),
        .testTarget(name: "BirdiCoreTests", dependencies: ["BirdiCore"]),
    ]
)
