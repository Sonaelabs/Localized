//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import PackagePlugin

/// Runs `LocalizedGenerator` for each string catalog of a target, but only when the catalog changed.
///
/// The code for `Texts.xcstrings` is in `Texts.localized.swift`. It loads the catalog from the target's
/// bundle, so `Package.swift` has to declare each catalog: `.copy("Texts.xcstrings")`.
@main struct LocalizedPlugin: BuildToolPlugin {

	func createBuildCommands(context: PluginContext, target: any Target) throws -> [Command] {
		guard let target = target as? SwiftSourceModuleTarget else {
			return []
		}

		let sources = target.sourceFiles.map(\.url)
		let catalogs = sources.filter { $0.pathExtension == "xcstrings" }
		let generator = try context.tool(named: "LocalizedGenerator")

		return catalogs.map { catalog in
			let name = catalog.deletingPathExtension().lastPathComponent
			let output = context.pluginWorkDirectoryURL.appending(path: "\(name).localized.swift")
			let catalogsPath = catalog.path(percentEncoded: false)
			let outputPath = output.path(percentEncoded: false)

			return .buildCommand(
				displayName: "Generating code for \(catalog.lastPathComponent)",
				executable: generator.url,
				arguments: [catalogsPath, outputPath],
				inputFiles: [catalog],
				outputFiles: [output],
			)
		}
	}
}
