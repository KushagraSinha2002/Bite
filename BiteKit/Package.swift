// swift-tools-version: 6.4
import PackageDescription

let sharedSwiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ApproachableConcurrency"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .treatAllWarnings(as: .error),
]

let package = Package(
    name: "BiteKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v27)],
    products: [
        .library(name: "BiteDomain", targets: ["BiteDomain"]),
        .library(name: "BitePersistence", targets: ["BitePersistence"]),
        .library(name: "BiteServices", targets: ["BiteServices"]),
        .library(name: "BiteDesignSystem", targets: ["BiteDesignSystem"]),
        .library(name: "BiteTestSupport", targets: ["BiteTestSupport"]),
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
            name: "BiteServices",
            dependencies: ["BiteDomain"],
            resources: [.copy("Resources/FoodCatalog.json"), .copy("Resources/ConfidenceCalibration.json")],
            swiftSettings: sharedSwiftSettings
        ),
        .target(
            name: "BiteTestSupport",
            dependencies: ["BiteDomain"],
            swiftSettings: sharedSwiftSettings
        ),
        .target(
            name: "BiteDesignSystem",
            resources: [.process("Resources")],
            swiftSettings: sharedSwiftSettings + [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "BiteDomainTests",
            dependencies: ["BiteDomain", "BiteTestSupport"],
            swiftSettings: sharedSwiftSettings
        ),
        .testTarget(
            name: "BitePersistenceTests",
            dependencies: ["BitePersistence", "BiteDomain", "BiteTestSupport"],
            swiftSettings: sharedSwiftSettings
        ),
        .testTarget(
            name: "BiteServicesTests",
            dependencies: ["BiteServices", "BiteDomain", "BiteTestSupport"],
            resources: [.copy("Fixtures")],
            swiftSettings: sharedSwiftSettings
        ),
        .testTarget(
            name: "BiteEvaluations",
            dependencies: ["BiteServices", "BiteDomain"],
            resources: [.copy("Resources/descriptions.json")],
            swiftSettings: sharedSwiftSettings
        ),
        .testTarget(
            name: "BiteDesignSystemTests",
            dependencies: ["BiteDesignSystem"],
            swiftSettings: sharedSwiftSettings + [.defaultIsolation(MainActor.self)]
        ),
    ]
)
