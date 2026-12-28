//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

/// Compares the language a table picks with `Bundle.preferredLocalizations(from:forPreferences:)`.
///
/// Only for catalogs that have the base language of every regional variant. Without it, Foundation
/// picks a similar region, but a table uses the source language.
///
/// Tables use Foundation's parents, but the bundle's matching has a few rules of its own. Fails if
/// an update of Foundation changes either. If the new result is fine, update `knownDifferences`.
struct MatchingTests {

	private static let knownDifferences: Set<String> = [
		// `Locale(identifier:)` turns "no" into "nb", and drops the script of "sr-Cyrl-ME".
		"no", "sr-Cyrl-ME",
		// The bundle gives Nynorsk readers Bokmål. Its parent is "no".
		"nn", "nn-NO",
		// The parent of Haitian Creole is French. The bundle doesn't use it.
		"ht", "ht-HT",
		// The bundle prefers en-GB or en-AU. Their parent is "en-001".
		"en-AG", "en-PG", "en-PN",
	]

	private static let identifiers = Locale.availableIdentifiers
		.map { $0.replacing("_", with: "-") }
		.filter { !knownDifferences.contains($0) }
		.sorted()

	/// `Regions.xcstrings` as is. Foundation loads the same file, compiled by the build.
	private let table: Table

	init() throws {
		let resources = try #require(Bundle.module.url(forResource: "Resources", withExtension: nil))
		table = Table(name: "Regions", bundle: try #require(Bundle(url: resources)))
	}

	@Test("Every locale gets the same language as with Foundation", arguments: [
		// Languages without regions
		["en", "de", "es", "fr", "it", "ja", "pl", "pt", "nb", "sr", "ar"],
		// Languages with regional variants
		["en", "en-GB", "en-AU", "en-IN", "es", "es-419", "es-MX", "fr", "fr-CA", "pt-BR", "pt-PT", "zh-Hans", "zh-Hant", "zh-HK"],
		["de", "de-AT", "de-CH", "ar", "ar-SA", "fr", "fr-BE", "fr-CH", "pt", "pt-PT", "sr", "sr-Latn", "no"],
		// Main regions written out. Not en-US: Foundation then gives `en-ID` and others en-GB.
		["en", "en-GB", "de-DE", "es-ES", "es-419", "fr-FR", "fr-CA", "pt-BR", "zh-CN", "zh-TW", "zh-HK"],
	])
	func matching(languages: [String]) throws {
		// The text is the language's name. Without a match, it's the key: the source language has none.
		let localizations = languages.map { #""\#($0)": { "stringUnit": { "value": "\#($0)" } }"# }.joined(separator: ", ")
		let json = #"{ "sourceLanguage": "xx", "strings": { "none": { "localizations": { \#(localizations) } } } }"#
		let table = Table(name: "Inline", catalog: try JSONDecoder().decode(Catalog.self, from: Data(json.utf8)))

		// Sorted, because Foundation takes the first of equally close languages.
		let available = languages.sorted()
		// Without a match, Foundation chooses a localization itself. A table uses the source language.
		let fallback = Bundle.preferredLocalizations(from: available, forPreferences: ["xx"])

		let mismatches = Self.identifiers.compactMap { identifier -> String? in
			let language = table.localize("none", locale: Locale(identifier: identifier))
			let expected = Bundle.preferredLocalizations(from: available, forPreferences: [identifier])

			if language == expected.first || (language == "none" && expected == fallback) {
				return nil
			}
			return "\(identifier) → \(language), Foundation \(expected)"
		}

		#expect(mismatches.isEmpty, "\(mismatches.count): \(mismatches.prefix(20).joined(separator: "; "))")
	}

	// MARK: Loaded strings

	/// The text Foundation loads for `locale`. `String(localized:locale:)` only formats with its locale.
	private func foundation(_ key: String.LocalizationValue, _ locale: Locale) -> String {
		String(localized: LocalizedStringResource(key, table: "Regions", locale: locale, bundle: .module))
	}

	@Test("Every locale loads the same text as with Foundation")
	func loading() {
		let mismatches = Self.identifiers.compactMap { identifier -> String? in
			let locale = Locale(identifier: identifier)
			let text = table.localize("language", locale: locale)
			let expected = foundation("language", locale)

			return text == expected ? nil : "\(identifier) → \(text), Foundation \(expected)"
		}

		#expect(mismatches.isEmpty, "\(mismatches.count): \(mismatches.prefix(20).joined(separator: "; "))")
	}

	@Test("Regions load the same plurals and numbers as with Foundation", arguments: [0, 1, 2, 1_234_567])
	func plurals(count: Int) {
		// Only languages the catalog has. For others, a table formats the source language's text with the
		// source language's rule and numbers, and Foundation with the reader's.
		let identifiers = Self.identifiers.filter { identifier in
			["de", "en", "es", "pt", "zh"].contains(Locale(identifier: identifier).language.languageCode)
		}
		let mismatches = identifiers.compactMap { identifier -> String? in
			let locale = Locale(identifier: identifier)
			let text = table.localize("guests %lld", arguments: [.integer(count)], locale: locale)
			let expected = foundation("guests \(count)", locale)

			// See `pluralRule`.
			if count == 0, text == "pt-PT other 0", identifier != "pt-PT" {
				return nil
			}
			return text == expected ? nil : "\(identifier) → \(text), Foundation \(expected)"
		}

		#expect(mismatches.isEmpty, "\(mismatches.count): \(mismatches.prefix(20).joined(separator: "; "))")
	}

	@Test("Unlike with Foundation, the text's language selects the plural, not the reader's")
	func pluralRule() {
		let locale = Locale(identifier: "pt-AO")

		// 0 is `one` in pt, but `other` in pt-PT.
		#expect(table.localize("guests %lld", arguments: [.integer(0)], locale: locale) == "pt-PT other 0")
		#expect(foundation("guests \(0)", locale) == "pt-PT one 0")
	}

	@Test("Unlike with Foundation, a string missing in a regional variant uses the parent's", arguments: [
		("es-MX", "es"),
		("en-GB", "en"),
	])
	func missingInRegion(identifier: String, expected: String) {
		let locale = Locale(identifier: identifier)

		#expect(table.localize("base", locale: locale) == expected)
		#expect(foundation("base", locale) == "base")
	}
}
