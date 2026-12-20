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
