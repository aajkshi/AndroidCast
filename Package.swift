// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AndroidCast",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "AndroidCast", targets: ["AndroidCast"])
    ],
    targets: [
        .executableTarget(
            name: "AndroidCast",
            path: "Sources/AndroidCast"
        )
    ]
)
