// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "flutter_mastg_security",
    platforms: [
        .iOS("14.0")
    ],
    products: [
        .library(name: "flutter-mastg-security", targets: ["flutter_mastg_security"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "flutter_mastg_security",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
