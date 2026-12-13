// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Localized",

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

		.testTarget(
			name: "LocalizedTests",
			dependencies: [
				"Localized",
			],
			resources: [
				.copy("Resources"),
			],
		),
    ],
)
