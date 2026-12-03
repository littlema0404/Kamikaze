// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PonyBar",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "PonyBar",
            path: "Sources/PonyBar",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
