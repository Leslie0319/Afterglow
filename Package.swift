// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Afterglow",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LumenKit", targets: ["LumenKit"]),
        .library(name: "LumenUI", targets: ["LumenUI"]),
        .executable(name: "Afterglow", targets: ["Afterglow"])
    ],
    targets: [
        .target(name: "LumenBridge"),
        .target(name: "LumenKit", dependencies: ["LumenBridge"]),
        .target(name: "LumenUI", dependencies: ["LumenKit"]),
        .executableTarget(name: "Afterglow", dependencies: ["LumenUI"]),
        .testTarget(name: "LumenKitTests", dependencies: ["LumenKit"]),
        .testTarget(name: "LumenUITests", dependencies: ["LumenUI", "LumenKit"])
    ]
)
