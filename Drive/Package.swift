// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Drive",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "tally-drive", targets: ["TallyDrive"])],
    dependencies: [.package(path: "../ClientCore")],
    targets: [
        .executableTarget(name: "TallyDrive", dependencies: ["ClientCore"]),
        .testTarget(name: "DriveTests", dependencies: ["TallyDrive", "ClientCore"]),
    ]
)
