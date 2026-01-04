// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DotNetTerminal",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "DotNetTerminal", targets: ["DotNetTerminal"]),
    ],
    targets: [
        .target(name: "DotNetTerminal"),
    ]
)
