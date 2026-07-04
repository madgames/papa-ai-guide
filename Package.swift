// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "RMXStudioPro",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "RMXStudioPro",
            path: "Sources/RMXStudioPro"
        )
    ]
)
