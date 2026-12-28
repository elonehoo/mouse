// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "mouse",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "MouseCore",
            targets: ["MouseCore"]
        ),
        .executable(
            name: "mouse",
            targets: ["mouse"]
        ),
        .executable(
            name: "MouseApp",
            targets: ["MouseApp"]
        ),
    ],
    targets: [
        .target(
            name: "MouseCore",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("AppKit"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .executableTarget(
            name: "mouse",
            dependencies: ["MouseCore"]
        ),
        .executableTarget(
            name: "MouseApp",
            dependencies: ["MouseCore"],
            resources: [
                .process("Resources"),
            ],
            linkerSettings: [
                .linkedFramework("SwiftUI"),
                .linkedFramework("AppKit"),
            ]
        ),
        .testTarget(
            name: "mouseTests",
            dependencies: ["MouseCore"]
        ),
    ]
)
