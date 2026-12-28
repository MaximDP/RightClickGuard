// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "RightClickGuard",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "RightClickGuard", targets: ["RightClickGuard"])
    ],
    targets: [
        .target(name: "ClickGuardCore"),
        .executableTarget(
            name: "RightClickGuard",
            dependencies: ["ClickGuardCore"]
        )
    ]
)
