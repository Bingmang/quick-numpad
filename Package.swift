// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "QuickNumpad",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "QuickNumpad", targets: ["QuickNumpad"])],
    targets: [
        .target(name: "NumpadCore"),
        .executableTarget(name: "QuickNumpad", dependencies: ["NumpadCore"]),
        .testTarget(name: "NumpadCoreTests", dependencies: ["NumpadCore"])
    ]
)
