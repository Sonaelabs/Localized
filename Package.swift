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
				"LocalizedGenerator",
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
