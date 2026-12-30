//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

package struct Catalog: Decodable, Sendable {

	package struct Entry: Decodable, Sendable {
		typealias Localizations = [String: Localization]

		/// Context for translators, e.g. what each placeholder contains.
		package let comment: String?

		let localizations: Localizations?

		/// `false` if the key is marked "Don't translate" in Xcode, otherwise missing.
		let shouldTranslate: Bool?
	}

	// MARK: -

	let sourceLanguage: String
	package let strings: [String: Entry]
}

// MARK: -

extension Catalog {

	/// Every language any key is localized in.
	var languages: Set<String> {
		Set(strings.values.flatMap { $0.localizations.map { Array($0.keys) } ?? [] })
	}
}
