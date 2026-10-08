// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MonitorFit",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "MonitorFit", targets: ["MonitorFit"])],
    targets: [
        .target(name: "NativeDisplayBridge", linkerSettings: [.linkedFramework("CoreGraphics"), .linkedFramework("AppKit")]),
        .executableTarget(name: "MonitorFit", dependencies: ["NativeDisplayBridge"], exclude: ["EditorView.swift", "MonitorLayoutOverlay.swift", "PointerRouter.swift", "WindowMover.swift", "Widgets.swift"], swiftSettings: [.swiftLanguageMode(.v5)])
    ]
)
