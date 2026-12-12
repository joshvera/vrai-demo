// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "SwiftServer",
    platforms: [.macOS(.v14)],
    targets: [.executableTarget(name: "SwiftServer")]
)
