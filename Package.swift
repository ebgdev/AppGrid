// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AppGrid",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "AppGrid", path: "Sources/AppGrid")
    ]
)
