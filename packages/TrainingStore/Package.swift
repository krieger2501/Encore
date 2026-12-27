// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "TrainingStore",
    platforms: [.iOS(.v27), .watchOS(.v27), .macOS(.v26)],
    products: [
        .library(name: "TrainingStore", targets: ["TrainingStore"])
    ],
    dependencies: [
        .package(path: "../TrainingCore"),
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.12.1"),
    ],
    targets: [
        .target(
            name: "TrainingStore",
            dependencies: [
                .product(name: "TrainingCore", package: "TrainingCore"),
                .product(name: "GRDB", package: "GRDB.swift"),
            ]
        ),
        .testTarget(name: "TrainingStoreTests", dependencies: ["TrainingStore"]),
    ]
)
