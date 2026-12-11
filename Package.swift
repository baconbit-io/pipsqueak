// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Pipsqueak",
    // Safari's version number follows the macOS version from 26 on, which PlayerWebView relies on.
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(name: "Pipsqueak"),
        .testTarget(name: "PipsqueakTests", dependencies: ["Pipsqueak"]),
    ]
)
