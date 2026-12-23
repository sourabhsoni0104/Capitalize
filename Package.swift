// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Capitalize",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.10.1"),
    ],
    targets: [
        .target(name: "CapitalizeCore"),
        .executableTarget(
            name: "Capitalize",
            dependencies: [
                "CapitalizeCore",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            linkerSettings: [
                // Sparkle.framework is embedded in Capitalize.app/Contents/Frameworks.
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
            ]
        ),
        .testTarget(
            name: "CapitalizeCoreTests",
            dependencies: ["CapitalizeCore"]
        ),
    ]
)
