// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "SwanList",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
        .tvOS(.v16),
        .watchOS(.v9)
    ],
    products: [
        .library(name: "SwanList", targets: ["SwanList"])
    ],
    dependencies: [
        .package(url: "https://github.com/SwanSuite/SwanCore", from: "1.1.0")
    ],
    targets: [
        .target(
            name: "SwanList",
            dependencies: [.product(name: "SwanCore", package: "SwanCore")],
            path: "Sources"
        ),
        .testTarget(
            name: "SwanListTests",
            dependencies: [
                "SwanList",
                .product(name: "SwanCore", package: "SwanCore")
            ],
            path: "Tests"
        )
    ]
)
