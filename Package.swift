// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DualDock",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "DualDock", targets: ["DualDock"]),
    ],
    targets: [
        // Pure geometry: layouts, snap areas, Dock reservation. No AppKit, fully unit-testable.
        .target(name: "DualDockCore", path: "Sources/DualDockCore"),
        // The menu bar app: AppKit, Accessibility, Carbon hotkeys, System Events.
        .executableTarget(name: "DualDock", dependencies: ["DualDockCore"], path: "Sources/DualDock"),
        .testTarget(name: "DualDockCoreTests", dependencies: ["DualDockCore"], path: "Tests/DualDockCoreTests"),
    ]
)
