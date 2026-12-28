// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "CrewKit",
    platforms: [.iOS(.v27), .macOS(.v26)],
    products: [.library(name: "CrewKit", targets: ["CrewKit"])],
    dependencies: [.package(path: "../TrainingCore")],
    targets: [
        .target(name: "CrewKit", dependencies: ["TrainingCore"]),
        .testTarget(name: "CrewKitTests", dependencies: ["CrewKit"]),
    ]
)
