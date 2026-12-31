// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription
import CompilerPluginSupport

let package = Package(
    name: "Forma",
    platforms: [
        .macOS(.v27),
    ],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "Forma",
            targets: ["Forma"]
        ),
        .library(
            name: "FormaJSON",
            targets: ["FormaJSON"]
        ),
    ],
    traits: [
        .default(enabledTraits: [
            "Macros",
        ]),
        .trait(name: "Macros", description: "Codable macros"),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax", from: "604.0.0"),
        // .package(url: "https://github.com/swiftty/swift-project-starter", from: "0.3.0"),
        // AUTO GENERATED ↓: swift-project-starter: deps
        .package(url: "https://github.com/swiftty/swift-format-plugin", from: "1.0.0"),
        // AUTO GENERATED ↑: swift-project-starter: deps
        .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.5.0"),
    ],
    targets: [
        .target(
            name: "Forma",
            dependencies: [
                "FormaCore",
                .target(
                    name: "FormaMacros",
                    condition: .when(traits: ["Macros"]),
                ),
            ],
        ),
        .target(
            name: "FormaCore",
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
                .enableExperimentalFeature("Lifetimes")
            ],
        ),
        .target(
            name: "FormaJSON",
            dependencies: [
                "FormaCore",
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
                .enableExperimentalFeature("Lifetimes"),
            ],
        ),
        .target(
            name: "FormaMacros",
            dependencies: [
                "FormaCore",
                "FormaMacroPlugin",
            ]
        ),

        .macro(
            name: "FormaMacroPlugin",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftDiagnostics", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),

        // MARK: -
        .testTarget(
            name: "FormaTests",
            dependencies: [
                "FormaCore",
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
                .enableExperimentalFeature("Lifetimes"),
            ],
        ),
        .testTarget(
            name: "FormaJSONTests",
            dependencies: [
                "FormaCore",
                "FormaJSON",
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
                .enableExperimentalFeature("Lifetimes"),
            ],
        ),
        .testTarget(
            name: "FormaMacroPluginTests",
            dependencies: [
                "FormaMacroPlugin",
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacrosTestSupport", package: "swift-syntax"),
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
        .testTarget(
            name: "FormaIntegrationTests",
            dependencies: [
                "Forma",
                "FormaJSON",
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        )
    ]
)

// AUTO GENERATED ↓: swift-project-starter: settings
for target in package.targets {
    if [.executable, .test, .regular].contains(target.type) {
        target.swiftSettings = (target.swiftSettings ?? []) + [
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableUpcomingFeature("ImmutableWeakCaptures"),
            .enableUpcomingFeature("ExistentialAny")
        ]
        target.plugins = (target.plugins ?? []) + [
            .plugin(name: "Lint", package: "swift-format-plugin")
        ]
    }
}
// AUTO GENERATED ↑: swift-project-starter: settings
