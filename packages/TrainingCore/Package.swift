// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "TrainingCore",
    platforms: [.iOS(.v27), .watchOS(.v27), .macOS(.v26)],
    products: [
        .library(name: "TrainingCore", targets: ["TrainingCore"]),
        .executable(name: "import-check", targets: ["import-check"]),
    ],
    targets: [
        .target(name: "TrainingCore"),
        .executableTarget(name: "import-check", dependencies: ["TrainingCore"]),
        .testTarget(
            name: "TrainingCoreTests",
            dependencies: ["TrainingCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
