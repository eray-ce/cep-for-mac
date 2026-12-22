// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CEpim",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "CEpim", targets: ["CEpim"])
    ],
    targets: [
        .executableTarget(
            name: "CEpim",
            path: "Sources/CEpim",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("CryptoKit"),
                .linkedFramework("ServiceManagement"),
                .linkedLibrary("sqlite3")
            ]
        )
    ]
)
