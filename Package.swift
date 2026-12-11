// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TaskPing",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "TaskPing", targets: ["TaskPing"])
    ],
    targets: [
        .executableTarget(
            name: "TaskPing",
            path: "TaskPing",
            exclude: ["Resources", "GoogleOAuthClientSecret.example.txt"],
            resources: [
                .copy("GoogleOAuthClientID.txt"),
                .copy("GoogleOAuthClientSecret.txt")
            ]
        ),
        .testTarget(
            name: "TaskPingTests",
            dependencies: ["TaskPing"],
            path: "Tests/TaskPingTests"
        )
    ]
)
