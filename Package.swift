// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Kamikaze",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Kamikaze",
            path: "Sources/Kamikaze",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
