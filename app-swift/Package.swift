// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EngineApp",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "EngineApp", targets: ["EngineApp"]),
        .library(name: "EngineClient", targets: ["EngineClient"]),
    ],
    targets: [
        .executableTarget(
            name: "EngineApp",
            dependencies: ["EngineClient"],
            path: "Sources/EngineApp"
        ),
        .target(
            name: "EngineClient",
            dependencies: [],
            path: "Sources/EngineClient"
        ),
    ]
)
