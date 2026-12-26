// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Fiske",
    platforms: [.macOS(.v14)],
    targets: [
        // Thin C shim that loads Apple's private touch framework at runtime.
        .target(name: "CMultitouch"),
        // Pure logic: gestures, settings, scroll maths. No AppKit, fully unit tested.
        .target(name: "FiskeCore"),
        .executableTarget(name: "Fiske", dependencies: ["CMultitouch", "FiskeCore"]),
        .testTarget(name: "FiskeCoreTests", dependencies: ["FiskeCore"]),
        .testTarget(name: "FiskeTests", dependencies: ["Fiske", "FiskeCore"]),
    ]
)
