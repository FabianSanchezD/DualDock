// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DualDock",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "DualDock", targets: ["DualDock"]),
    ],
    targets: [
        .executableTarget(name: "DualDock", path: "Sources/DualDock"),
    ]
)
