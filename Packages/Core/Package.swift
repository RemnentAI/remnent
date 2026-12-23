// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Core",
    // macOS is listed so `swift test` runs on the development Mac without a simulator.
    platforms: [.iOS("27.0"), .macOS("26.0")],
    products: [
        .library(name: "Core", targets: ["Core"])
    ],
    targets: [
        .target(name: "Core"),
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
    ]
)
