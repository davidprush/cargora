// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Cargora",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "CargoraCore", targets: ["CargoraCore"]),
        .executable(name: "Cargora", targets: ["CargoraApp"]),
    ],
    targets: [
        // Every rule, every file operation and all saved data. No windows.
        .target(name: "CargoraCore"),
        .target(name: "CargoraUI", dependencies: ["CargoraCore"]),
        .executableTarget(name: "CargoraApp", dependencies: ["CargoraCore", "CargoraUI"]),
        .testTarget(name: "CargoraTests", dependencies: ["CargoraCore", "CargoraUI"]),
    ]
)
