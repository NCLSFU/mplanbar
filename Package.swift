// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MPlanBar",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "MPlanBar",
            path: "Sources/MPlanBar"
        )
    ]
)
