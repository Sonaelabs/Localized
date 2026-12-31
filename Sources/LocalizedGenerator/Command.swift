//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import Localized

/// Writes the Swift file for a catalog, and prints what's wrong in the catalog.
///
/// The build tool plugin runs it with the paths of the catalog and of the Swift file.
@main
struct Command {

	static func main() {
		guard CommandLine.arguments.count == 3 else {
			fail("Usage: LocalizedGenerator <catalog> <Swift file>")
		}

		let input = CommandLine.arguments[1]
		let output = CommandLine.arguments[2]

		do {
			let swift = URL(filePath: output)
			let catalog = URL(filePath: input)
			try generate(from: catalog, to: swift)

		} catch {
			fail("\(input): error: \(error.localizedDescription)")
		}
	}

	static func generate(from input: URL, to output: URL) throws {
		let data = try Data(contentsOf: input)

		let path = input.path(percentEncoded: false)
		let diagnostics = Diagnostics(path: path, data: data)

		do {
			let decoder = JSONDecoder()
			let namedPath = input.deletingPathExtension()
			let catalog = try decoder.decode(Catalog.self, from: data)
			let generator = Generator(name: namedPath.lastPathComponent, catalog: catalog)

			let messages = diagnostics.messages(for: catalog)
			messages.forEach { print($0) }

			if catalog.problems.contains(where: { $0.severity == .error }) {
				exit(1)
			}

			try generator.code.write(to: output, atomically: false, encoding: .utf8)

		} catch let error as DecodingError {
			let message = diagnostics.message(for: error)
			fail(message)
		}
	}

	/// Without a Swift file, the build can't continue.
	private static func fail(_ message: String) -> Never {
		print(message)
		exit(1)
	}
}
