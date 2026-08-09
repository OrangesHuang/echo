// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Echo",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "HookProtocol", path: "Sources/HookProtocol"),
        .executableTarget(
            name: "Echo",
            dependencies: ["HookProtocol"],
            path: "Sources/Echo",
            linkerSettings: [.linkedFramework("AppKit")]
        ),
        .executableTarget(
            name: "echo-notify",
            dependencies: ["HookProtocol"],
            path: "Sources/echo-notify"
        ),
    ]
)
