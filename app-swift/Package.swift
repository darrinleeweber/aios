// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "R3macLearnerHub",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "R3macLearnerHub", targets: ["R3macLearnerHub"])
    ],
    targets: [
        .executableTarget(
            name: "R3macLearnerHub",
            dependencies: ["R3macModels"],
            path: "Sources/R3macLearnerHub",
            resources: [.process("Resources")]
        ),
        .target(
            name: "R3macModels",
            path: "Sources/R3macModels"
        ),
        .testTarget(
            name: "R3macLearnerHubTests",
            dependencies: ["R3macModels"],
            path: "tests",
            sources: ["R3macLearnerHubTests.swift"]
        )
    ]
)
