// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MicrometerSimulator",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MicrometerSimulator", targets: ["MicrometerSimulator"])
    ],
    targets: [
        .target(
            name: "MicrometerCore",
            path: "Sources/MicrometerCore"
        ),
        .executableTarget(
            name: "MicrometerSimulator",
            dependencies: ["MicrometerCore"],
            path: "Sources/MicrometerSimulator"
        ),
        .testTarget(
            name: "MicrometerCoreTests",
            dependencies: ["MicrometerCore"],
            path: "Tests/MicrometerCoreTests"
        )
    ]
)
