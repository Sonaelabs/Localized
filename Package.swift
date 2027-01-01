// swift-tools-version: 6.4
import PackageDescription

let package = Package(
	name: "localized",

	platforms: [
		.macOS(.v26),
	],

	products: [
		.library(
			name: "Localized",
			targets: [
				"Localized",
			],
		),

		.plugin(
			name: "LocalizedPlugin",
			targets: [
				"LocalizedPlugin",
			],
		),
	],

	targets: [
		.target(
			name: "Localized",
		),

		.executableTarget(
			name: "LocalizedGenerator",
			dependencies: [
				"Localized",
			],
		),

		.plugin(
			name: "LocalizedPlugin",
			capability: .buildTool(),
			dependencies: [
				"LocalizedGenerator",
			],
		),

		.testTarget(
			name: "LocalizedTests",
			dependencies: [
				"Localized",
			],
			resources: [
				.copy("Resources"),
			],
		),

		.testTarget(
			name: "LocalizedGeneratorTests",
			dependencies: [
				"Localized",
				"LocalizedGenerator",
			],
		),

		.testTarget(
			name: "LocalizedPluginTests",
			dependencies: [
				"Localized",
			],
			resources: [
				.copy("Texts.xcstrings"),
			],
			plugins: [
				"LocalizedPlugin",
			],
		),

		.testTarget(
			name: "IsolationTests",
			dependencies: [
				"Localized",
			],
			resources: [
				.copy("Isolation.xcstrings"),
			],
			swiftSettings: [
				.defaultIsolation(MainActor.self),
			],
			plugins: [
				"LocalizedPlugin",
			],
		),
	],
)

#if os(macOS)
// Compares tables with Foundation, which only localizes on Apple platforms.
package.targets.append(
	.testTarget(
		name: "FoundationTests",
		dependencies: [
			"Localized",
		],
		resources: [
			// The same catalog twice: compiled for Foundation, and as is for the table.
			.process("../LocalizedTests/Resources/Regions.xcstrings"),
			.copy("../LocalizedTests/Resources"),
		],
	),
)
#endif
