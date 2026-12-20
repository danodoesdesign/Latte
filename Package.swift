// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Latte",
    platforms: [
        .macOS(.v26),
    ],
    products: [
        .library(name: "LatteCore", targets: ["LatteCore"]),
        .executable(name: "Latte", targets: ["Latte"]),
        .executable(name: "LatteTool", targets: ["LatteTool"]),
        .executable(name: "EspressoRotationHelper", targets: ["EspressoRotationHelper"]),
    ],
    targets: [
        // Display discovery, DDC/CI, rotation, arrangement geometry, brightness
        // profiles. UI-independent.
        .target(
            name: "LatteCore",
            linkerSettings: [
                .linkedFramework("CoreGraphics"),
                .linkedFramework("IOKit"),
            ]
        ),
        // Every view and the observable model. A library so the tests, the
        // previews, and the render tool share it without touching the app.
        .target(
            name: "LatteUI",
            dependencies: ["LatteCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI"),
            ]
        ),
        // The menu-bar app: the scene and the application delegate only.
        .executableTarget(
            name: "Latte",
            dependencies: ["LatteUI"]
        ),
        // Renders the menu's preview states to PNGs offscreen; used by CI.
        .executableTarget(
            name: "RenderPreviews",
            dependencies: ["LatteUI"],
            path: "Tools/RenderPreviews"
        ),
        // Developer diagnostics; not shipped in the app bundle.
        .executableTarget(
            name: "LatteTool",
            dependencies: ["LatteCore"]
        ),
        // Fresh-process rotation and arrangement helper, bundled at
        // Contents/Helpers/EspressoRotationHelper. Its name is part of the
        // installed contract and must not change.
        .executableTarget(
            name: "EspressoRotationHelper",
            dependencies: ["LatteCore"]
        ),
        .testTarget(
            name: "LatteCoreTests",
            dependencies: ["LatteCore"]
        ),
        .testTarget(
            name: "LatteUITests",
            dependencies: ["LatteUI"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
