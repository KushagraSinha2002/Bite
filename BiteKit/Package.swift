// swift-tools-version: 6.4
import PackageDescription

let sharedSwiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ApproachableConcurrency"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .treatAllWarnings(as: .error),
]

let package = Package(
    name: "BiteKit",
    platforms: [.iOS(.v27)],
    products: [
        .library(name: "BiteDomain", targets: ["BiteDomain"]),
        .library(name: "BitePersistence", targets: ["BitePersistence"]),
        .library(name: "BiteDesignSystem", targets: ["BiteDesignSystem"]),
    ],
    targets: [
        .target(
            name: "BiteDomain",
            swiftSettings: sharedSwiftSettings
        ),
        .target(
            name: "BitePersistence",
            dependencies: ["BiteDomain"],
            swiftSettings: sharedSwiftSettings
        ),
        .target(
            name: "BiteDesignSystem",
            swiftSettings: sharedSwiftSettings + [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "BiteDomainTests",
            dependencies: ["BiteDomain"],
            swiftSettings: sharedSwiftSettings
        ),
        .testTarget(
            name: "BitePersistenceTests",
            dependencies: ["BitePersistence", "BiteDomain"],
            swiftSettings: sharedSwiftSettings
        ),
        .testTarget(
            name: "BiteDesignSystemTests",
            dependencies: ["BiteDesignSystem"],
            swiftSettings: sharedSwiftSettings + [.defaultIsolation(MainActor.self)]
        ),
    ]
)
