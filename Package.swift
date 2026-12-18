// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Tidy",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TidyCore", targets: ["TidyCore"]),
        .executable(name: "Tidy", targets: ["Tidy"]),
    ],
    targets: [
        .target(name: "TidyCore", resources: [.copy("Resources")]),
        .executableTarget(name: "Tidy", dependencies: ["TidyCore"]),
        .testTarget(name: "TidyCoreTests", dependencies: ["TidyCore"]),
    ]
)
