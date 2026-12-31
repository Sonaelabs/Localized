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

	/// A catalog from its `strings` as JSON: `{ "key": { "language": <localization> } }`.
	///
	/// - Parameter untranslatable: The keys marked "Don't translate".
	static func catalog(source: String = "en", untranslatable: Set<String> = [], _ strings: [String: [String: String]]) throws -> Catalog {
		let entries = strings.map { key, localizations in
			let localizations = localizations.map { #""\#($0)": \#($1)"# }.joined(separator: ", ")
			let mark = untranslatable.contains(key) ? #""shouldTranslate": false, "# : ""
			return #""\#(key)": { \#(mark)"localizations": { \#(localizations) } }"#
		}
		let json = #"{ "sourceLanguage": "\#(source)", "version": "1.0", "strings": { \#(entries.joined(separator: ", ")) } }"#
		return try JSONDecoder().decode(Catalog.self, from: Data(json.utf8))
	}

	/// The JSON of a plain localization.
	static func plain(_ value: String) -> String {
		#"{ "stringUnit": { "state": "translated", "value": "\#(value)" } }"#
	}

	/// The JSON of a plural localization.
	static func plural(_ variants: KeyValuePairs<Plural.Category, String>) -> String {
		#"{ "variations": \#(variations(variants)) }"#
	}

	/// The JSON of a localization with one substitution.
	static func substituted(_ value: String, name: String, argNum: Int = 1, _ variants: KeyValuePairs<Plural.Category, String>) -> String {
		#"{ "stringUnit": { "state": "translated", "value": "\#(value)" }, "substitutions": { "\#(name)": { "argNum": \#(argNum), "formatSpecifier": "lld", "variations": \#(variations(variants)) } } }"#
	}

	private static func variations(_ variants: KeyValuePairs<Plural.Category, String>) -> String {
		let variants = variants.map { #""\#($0.rawValue)": \#(plain($1))"# }.joined(separator: ", ")
		return #"{ "plural": { \#(variants) } }"#
	}

	static func data(for catalog: String) throws -> Data {
		let url = try url(for: catalog)
		return try Data(contentsOf: url)
	}
}
