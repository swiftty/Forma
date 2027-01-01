// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "FormaBenchmarks",
    platforms: [
        .macOS(.v27)
    ],
    dependencies: [
        .package(name: "Forma", path: ".."),
        .package(url: "https://github.com/ordo-one/benchmark", from: "1.47.1"),
        .package(url: "https://github.com/swiftlang/swift-serialization", from: "0.1.2"),
        .package(url: "https://github.com/swiftty/swift-format-plugin", from: "1.0.0"),
    ],
    targets: [
        .target(
            name: "FormaBenchmarkSupport",
            dependencies: [
                .product(name: "Forma", package: "Forma"),
                .product(name: "Serialization", package: "swift-serialization"),
                .product(name: "SerializationJSON", package: "swift-serialization"),
            ],
            path: "FormaBenchmarkSupport",
            swiftSettings: [
                .enableUpcomingFeature("InternalImportsByDefault"),
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                .enableUpcomingFeature("MemberImportVisibility"),
                .enableUpcomingFeature("InferIsolatedConformances"),
                .enableUpcomingFeature("ImmutableWeakCaptures"),
                .enableUpcomingFeature("ExistentialAny"),
            ],
            plugins: [
                .plugin(name: "Lint", package: "swift-format-plugin")
            ],
        ),
        .executableTarget(
            name: "FormaDecoderBenchmark",
            dependencies: [
                .product(name: "Benchmark", package: "benchmark"),
                .product(name: "Forma", package: "Forma"),
                .product(name: "FormaJSON", package: "Forma"),
                .product(name: "Serialization", package: "swift-serialization"),
                .product(name: "SerializationJSON", package: "swift-serialization"),
                "FormaBenchmarkSupport",
            ],
            path: "FormaDecoderBenchmark",
            exclude: [
                "Fixtures"
            ],
            swiftSettings: [
                .enableUpcomingFeature("InternalImportsByDefault"),
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                .enableUpcomingFeature("MemberImportVisibility"),
                .enableUpcomingFeature("InferIsolatedConformances"),
                .enableUpcomingFeature("ImmutableWeakCaptures"),
                .enableUpcomingFeature("ExistentialAny"),
            ],
            plugins: [
                .plugin(name: "BenchmarkPlugin", package: "benchmark"),
                .plugin(name: "Lint", package: "swift-format-plugin"),
            ],
        ),
        .executableTarget(
            name: "FormaEncoderBenchmark",
            dependencies: [
                .product(name: "Benchmark", package: "benchmark"),
                .product(name: "Forma", package: "Forma"),
                .product(name: "FormaJSON", package: "Forma"),
                .product(name: "Serialization", package: "swift-serialization"),
                .product(name: "SerializationJSON", package: "swift-serialization"),
                "FormaBenchmarkSupport",
            ],
            path: "FormaEncoderBenchmark",
            swiftSettings: [
                .enableUpcomingFeature("InternalImportsByDefault"),
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                .enableUpcomingFeature("MemberImportVisibility"),
                .enableUpcomingFeature("InferIsolatedConformances"),
                .enableUpcomingFeature("ImmutableWeakCaptures"),
                .enableUpcomingFeature("ExistentialAny"),
            ],
            plugins: [
                .plugin(name: "BenchmarkPlugin", package: "benchmark"),
                .plugin(name: "Lint", package: "swift-format-plugin"),
            ],
        ),
    ],
)
