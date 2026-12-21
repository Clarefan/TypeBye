// swift-tools-version: 5.10
// Adapted from BeanMic for the standalone app and offline tests.
import PackageDescription

let package = Package(
    name: "TypeBye",
    platforms: [.macOS("26.0")],
    targets: [
        .target(
            name: "OpenBeanKit",
            path: "Sources/OpenBeanKit"
        ),
        .executableTarget(
            name: "TypeBye",
            dependencies: ["OpenBeanKit"],
            path: "Sources/TypeBye"
        ),
        .testTarget(name: "AudioTests", dependencies: ["TypeBye", "OpenBeanKit"]),
        .testTarget(
            name: "OpenBeanKitTests",
            dependencies: ["OpenBeanKit"],
            path: "Tests/OpenBeanKitTests"
        ),
    ]
)
