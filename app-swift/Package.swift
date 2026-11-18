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
            path: "Sources/R3macLearnerHub",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "R3macLearnerHubTests",
            dependencies: [],
            path: "tests",
            sources: ["R3macLearnerHubTests.swift"]
        )
    ]
)
