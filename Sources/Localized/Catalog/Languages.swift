//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation

extension Catalog {

	/// The languages of a catalog, and which of them a reader's language uses.
	struct Languages: Sendable {

		/// The languages as the catalog spells them, by language with its script and region, so that
		/// every spelling finds them.
		let names: [Locale.Language: String]

		init(of catalog: Catalog) {
			// If a catalog has both "pt" and "pt-BR", the spelling of the source language wins, otherwise the
			// first one in alphabetical order. That isn't always the shorter one: "zh-Hant" is before "zh-TW".
			let languages = catalog.languages.sorted()
			let source = languages.filter { $0 == catalog.sourceLanguage }
			names = Dictionary((source + languages).map { (Self.maximal(Locale.Language(identifier: $0)), $0) }) { first, _ in first }
		}

		/// The spelling that the catalog uses for the same language as `name`: "pt" for "pt-BR", if it has both.
		func spelling(of name: String) -> String? {
			names[Self.maximal(Locale.Language(identifier: name))]
		}

		/// The names of the catalog's languages for a reader's language, best first.
		func resolve(_ reader: Locale.Language) -> [String] {
			names(for: Self.parents(from: reader))
		}

		/// The names of those `parents` that the catalog has, in the same order.
		func names(for parents: some Sequence<Locale.Language>) -> [String] {
			parents.reduce(into: []) { result, parent in
				// "zh-Hans" and its parent "zh" are the same language.
				if let name = names[parent], name != result.last {
					result.append(name)
				}
			}
		}

		/// `language` and its parents, as Foundation defines them, with every component filled in.
		static func parents(from language: Locale.Language) -> some Sequence<Locale.Language> {
			sequence(first: language) { language in
				// The last one, "root", is its own parent.
				language.parent.flatMap { $0 == language ? nil : $0 }
			}
			.lazy.map(maximal)
		}

		/// The language with its default script and region: "pt" and "pt-BR" both become "pt-Latn-BR".
		/// `Locale.Language` compares its components as written, so they'd be different languages.
		static func maximal(_ language: Locale.Language) -> Locale.Language {
			Locale.Language(identifier: language.maximalIdentifier)
		}
	}
}
