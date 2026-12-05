// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription
import CompilerPluginSupport

let package = Package(
    name: "FormaDecoder",
    platforms: [
        .macOS(.v27),
    ],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "FormaDecoder",
            targets: ["FormaDecoder", "FormaDecoderMacros"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax", from: "604.0.0"),
        // .package(url: "https://github.com/swiftty/swift-project-starter", from: "0.3.0"),
        // AUTO GENERATED ↓: swift-project-starter: deps
        .package(url: "https://github.com/swiftty/swift-format-plugin", from: "1.0.0"),
        // AUTO GENERATED ↑: swift-project-starter: deps

        .package(url: "https://github.com/ordo-one/benchmark", from: "1.4.0"),
    ],
    targets: [
        .target(
            name: "FormaDecoder",
            dependencies: [],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
                .enableExperimentalFeature("Lifetimes")
            ],
        ),
        .target(
            name: "FormaDecoderMacros",
            dependencies: [
                "FormaDecoder",
                "FormaDecoderMacroPlugin"
            ]
        ),

        .macro(
            name: "FormaDecoderMacroPlugin",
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
            name: "FormaDecoderTests",
            dependencies: ["FormaDecoder"],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
                .enableExperimentalFeature("Lifetimes"),
            ],
        ),
        .testTarget(
            name: "FormaDecoderMacroPluginTests",
            dependencies: [
                "FormaDecoderMacroPlugin",
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacrosTestSupport", package: "swift-syntax"),
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
        .testTarget(
            name: "FormaDecoderIntegrationTests",
            dependencies: [
                "FormaDecoder",
                "FormaDecoderMacros",
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        )
    ]
)

// Benchmark of FormaDecoderBenchmark
package.targets += [
    .executableTarget(
        name: "FormaDecoderBenchmark",
        dependencies: [
            .product(name: "Benchmark", package: "benchmark"),
            "FormaDecoder",
            "FormaDecoderMacros",
        ],
        path: "Benchmarks/FormaDecoderBenchmark",
        exclude: [
            "Fixtures"
        ],
//        resources: [
//            // .github/workflows/benchmark.yml
//            .copy("Fixtures"),
//        ],
        plugins: [
            .plugin(name: "BenchmarkPlugin", package: "benchmark")
        ]
    ),
]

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
