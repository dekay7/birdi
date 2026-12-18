// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BirdiShared",
    platforms: [
        .iOS(.v26),
        .macOS(.v26),
        .watchOS(.v26),
    ],
    products: [
        .library(name: "BirdiShared", targets: ["BirdiShared"]),
    ],
    dependencies: [
        .package(path: "../BirdiCore"),
    ],
    targets: [
        .target(
            name: "BirdiShared",
            dependencies: [.product(name: "BirdiCore", package: "BirdiCore")]
        ),
        .testTarget(name: "BirdiSharedTests", dependencies: ["BirdiShared"]),
    ]
)
