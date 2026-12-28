//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

/// A struct representing a string catalog file.
package struct Catalog: Decodable, Sendable {

	/// A localized entry in a string catalog.
	package struct Entry: Decodable, Sendable {
		package typealias Localizations = [String: Localization]

		/// Context for translators, e.g. what each placeholder contains.
		package let comment: String?

		package let localizations: Localizations?
	}

	// MARK: -

	package let sourceLanguage: String
	package let strings: [String: Entry]
}

// MARK: -

extension Catalog {

	/// Every language any key is localized in.
	package var languages: Set<String> {
		Set(strings.values.flatMap { $0.localizations.map { Array($0.keys) } ?? [] })
	}
}
