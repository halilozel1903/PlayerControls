// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "PlayerControls",
    platforms: [
        .iOS(.v17),
        .tvOS(.v17),
    ],
    products: [
        .library(name: "PlayerControls", targets: ["PlayerControls"]),
    ],
    targets: [
        .target(name: "PlayerControls"),
        .testTarget(name: "PlayerControlsTests", dependencies: ["PlayerControls"]),
    ]
)
