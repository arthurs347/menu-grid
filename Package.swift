// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MenuGrid",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "MenuGrid",
            path: "Sources/MenuGrid"
        )
    ]
)
