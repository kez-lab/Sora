// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Sora",
    defaultLocalization: "ko",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "SoraCore", targets: ["SoraCore"]),
        .executable(name: "Sora", targets: ["Sora"])
    ],
    dependencies: [
        .package(url: "https://github.com/soniqo/speech-swift.git", revision: "e2fbb6d3de66ab5cb60440608ce1567e12778e87"),
        .package(url: "https://github.com/FluidInference/FluidAudio.git", from: "0.9.1")
    ],
    targets: [
        .target(
            name: "SoraCore",
            dependencies: [
                .product(name: "CohereTranscribeASR", package: "speech-swift"),
                .product(name: "AudioCommon", package: "speech-swift"),
                .product(name: "FluidAudio", package: "FluidAudio")
            ],
            path: "Sources/SoraCore"
        ),
        .executableTarget(
            name: "Sora",
            dependencies: [
                "SoraCore"
            ],
            path: "Sources/Sora"
        ),
        .testTarget(
            name: "SoraTests",
            dependencies: ["SoraCore", "Sora"],
            path: "Tests/SoraTests"
        )
    ]
)
