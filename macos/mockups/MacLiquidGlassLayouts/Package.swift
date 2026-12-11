// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "MacLiquidGlassLayouts",
    platforms: [
        .macOS(.v27),
    ],
    targets: [
        .executableTarget(
            name: "MacLiquidGlassLayouts",
            path: "Sources/MacLiquidGlassLayouts",
            resources: [
                .process("Resources"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)
