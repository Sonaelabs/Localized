//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

enum Fixture {

	static func url(for catalog: String) throws -> URL {
		let url = Bundle.module.url(forResource: catalog, withExtension: "xcstrings", subdirectory: "Resources")
		return try #require(url, "Missing fixture: Resources/\(catalog).xcstrings")
	}

	/// The `Resources` folder as a bundle, so `Table(name:bundle:)` finds catalogs at its root.
	static let bundle: Bundle = {
		guard let url = Bundle.module.url(forResource: "Resources", withExtension: nil), let bundle = Bundle(url: url) else {
			fatalError("Missing fixture folder: Resources")
		}
		return bundle
	}()

	/// A table from `Resources/<catalog>.xcstrings`.
	static func table(_ catalog: String) -> Table {
		Table(name: catalog, bundle: bundle)
	}

	static func data(for catalog: String) throws -> Data {
		let url = try url(for: catalog)
		return try Data(contentsOf: url)
	}
}
