// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "SingleFlightCache",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "StorageKit", targets: ["StorageDomain", "StorageData", "StoragePresentation"]),
    ],
    targets: [
        .target(name: "StorageDomain"),
        .target(name: "StorageData", dependencies: ["StorageDomain"]),
        .target(
            name: "StoragePresentation",
            dependencies: ["StorageDomain"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "StorageTests",
            dependencies: ["StorageDomain", "StorageData", "StoragePresentation"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
