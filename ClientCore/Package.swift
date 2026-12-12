// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "ClientCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "ClientCore", targets: ["ClientCore"])],
    targets: [
        .target(name: "ClientCore"),
        .testTarget(name: "ClientCoreTests", dependencies: ["ClientCore"]),
    ]
)
