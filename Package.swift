// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RE2PLAY",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "re2play", targets: ["RE2PLAY"])],
    targets: [
        .executableTarget(name: "RE2PLAY"),
        .testTarget(
            name: "RE2PLAYTests",
            dependencies: ["RE2PLAY"],
            path: "tests/RE2PLAYTests"
        )
    ]
)
