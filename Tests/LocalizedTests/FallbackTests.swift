//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

/// What a table renders when a catalog doesn't have exactly what was asked for.
struct FallbackTests {

	private func table(source: String = "en", _ strings: [String: [String: String]]) throws -> Table {
		try Table(name: "Inline", catalog: Fixture.catalog(source: source, strings))
	}

	/// A table with one key whose localizations are their own identifiers.
	private func table(source: String, languages: [String]) throws -> Table {
		try table(source: source, ["k": Dictionary(uniqueKeysWithValues: languages.map { ($0, Fixture.plain($0)) })])
	}

	private func localize(_ table: Table, _ count: Int, _ identifier: String) -> String {
		table.localize("k", arguments: [.integer(count)], locale: Locale(identifier: identifier))
	}

	// MARK: Plural rule

	@Test("Plurals use the rule of the text's language, not the locale's")
	func ruleOfText() throws {
		let variants: KeyValuePairs<Plural.Category, String> = [.one: "one", .other: "other %lld"]
		let european = try table(["k": ["en": Fixture.plural(variants), "pt-PT": Fixture.plural(variants)]])
		let both = try table(["k": ["en": Fixture.plural(variants), "pt-PT": Fixture.plural(variants), "pt-BR": Fixture.plural(variants)]])

		// 0 is `other` in pt-PT, but `one` in pt.
		#expect(localize(european, 0, "pt-AO") == "other 0")
		#expect(localize(both, 0, "pt-PT") == "other 0")
		#expect(localize(both, 0, "pt-BR") == "one")
	}

	// MARK: Regions

	/// The parents come from Foundation. Fails if an update changes them, also on Linux.
	@Test("Languages fall back to their parents, best first", arguments: [
		("es-MX", ["es-419", "es"]),
		("es-ES", ["es"]),
		("en-NZ", ["en-AU", "en-GB", "en"]),
		("en-US", ["en"]),
		("pt-AO", ["pt-PT", "pt-BR"]),
		("zh-MO", ["zh-HK", "zh-Hant"]),
		("en-IN", ["en-GB", "en"]),
		("nb-NO", ["nb"]),
		("zh-CN", ["zh-Hans"]),
		("nn", []),
	])
	func parents(identifier: String, expected: [String]) throws {
		var languages = ["ja", "en", "en-GB", "en-AU", "es", "es-419", "pt-BR", "pt-PT", "zh-Hans", "zh-Hant", "zh-HK", "nb"]

		// Without the best language, readers get the next one, and the source language at last.
		for language in expected + ["ja"] {
			let table = try table(source: "ja", languages: languages)

			#expect(table.localize("k", locale: Locale(identifier: identifier)) == language)
			languages.removeAll { $0 == language }
		}
	}

	@Test("Empty translations use the next language", arguments: [
		Fixture.plain(""),
		Fixture.plural([.one: "%lld", .other: ""]),
		Fixture.substituted("", name: "rooms", [.other: "%arg"]),
	])
	func empty(localization: String) throws {
		let table = try table(["k": [
			"en": Fixture.plain("en"), "es": Fixture.plain("es"), "es-419": localization, "de": localization,
		]])

		#expect(table.localize("k", locale: Locale(identifier: "es-MX")) == "es")
		#expect(table.localize("k", locale: Locale(identifier: "de")) == "en")
	}

	@Test("Prepared languages are the same as resolved ones, also with the script and region written out")
	func prepared() {
		let table = Fixture.table("Regions")
		let mismatches = Locale.availableIdentifiers.filter { identifier in
			let language = Locale(identifier: identifier).language
			let maximal = Locale.Language(identifier: language.maximalIdentifier)
			let expected = table.catalogLanguages.resolve(language)

			return table.languages[language] != expected || table.languages[maximal] != expected
		}

		#expect(mismatches.isEmpty, "\(mismatches.count): \(mismatches.prefix(20))")
	}

	@Test("Languages are also prepared without their script, if it's the default one")
	func preparedWithoutScript() {
		let table = Fixture.table("Regions")
		let mismatches = Locale.availableIdentifiers.filter { identifier in
			let language = Locale(identifier: identifier).language
			let short = Locale.Language(languageCode: language.languageCode, region: language.region)

			return short.maximalIdentifier == language.maximalIdentifier && table.languages[short] != table.catalogLanguages.resolve(short)
		}

		#expect(mismatches.isEmpty, "\(mismatches.count): \(mismatches.prefix(20))")
	}

	@Test("Languages that browsers send are prepared", arguments: [
		"en", "en-US", "en-GB", "de", "de-DE", "de-AT", "es-MX", "es-419", "pt-BR", "pt-PT", "fr-CA", "it-IT", "ja-JP",
		"zh-CN", "zh-TW", "zh-HK", "zh-Hans", "zh-Hans-CN", "zh-Hant-TW", "zh-Hant-HK", "sr-Latn", "nb-NO",
	])
	func preparedForBrowsers(identifier: String) {
		#expect(Fixture.table("Regions").languages[Locale(identifier: identifier).language] != nil)
	}

	@Test("Combinations that Foundation doesn't list still find their language", arguments: [
		("de-US", "de"),
		("de-JP", "de"),
		("ja-DE", "ja"),
		("pt-DE", "pt-BR"),
		("zh-Hant-US", "zh-Hant"),
		("it-JP", "en"),
	])
	func unlisted(identifier: String, expected: String) throws {
		let table = try table(source: "en", languages: ["en", "de", "ja", "pt-BR", "zh-Hans", "zh-Hant"])
		let locale = Locale(identifier: identifier)

		#expect(table.languages[locale.language] == nil)
		#expect(table.localize("k", locale: locale) == expected)
	}

	@Test("A language and its main region are the same", arguments: [
		("pt", "pt-BR"),
		("pt-BR", "pt-BR"),
		("de-DE", "de"),
		("en", "en-US"),
		("en-CA", "en-US"),
		("zh-Hant", "zh-TW"),
	])
	func mainRegion(identifier: String, expected: String) throws {
		let table = try table(source: "ja", languages: ["ja", "de", "en-US", "pt-BR", "zh-TW"])

		#expect(table.localize("k", locale: Locale(identifier: identifier)) == expected)
	}

	@Test("The spelling of the source language wins", arguments: ["en", "en-US", "en-CA", "en-GB", "fr"])
	func sourceSpelling(identifier: String) throws {
		let table = try table(source: "en-US", languages: ["en", "en-US"])

		#expect(table.localize("k", locale: Locale(identifier: identifier)) == "en-US")
	}

	@Test("Other regions, other scripts and unknown languages use the source language", arguments: [
		"en-US", "en", "es-ES", "pt-BR", "zh-CN", "sr-RS", "fr", "und", "", "xx",
	])
	func noMatch(identifier: String) throws {
		let table = try table(source: "de", languages: ["de", "en-GB", "es-419", "pt-PT", "zh-Hant", "sr-Latn"])

		#expect(table.localize("k", locale: Locale(identifier: identifier)) == "de")
	}

	@Test("Explicit scripts and unusual spellings match", arguments: [
		("zh-Hant-TW", "zh-Hant"),
		("zh-Hant-HK", "zh-HK"),
		("zh_HK", "zh-HK"),
		("zh-Hans-CN", "zh-Hans"),
		("fr-CA", "fr_CA"),
		("pt-Latn-AO", "pt-PT"),
		("de_DE@calendar=buddhist", "de"),
		("sr-ME", "sr-Latn"),
	])
	func spelling(identifier: String, expected: String) throws {
		let table = try table(source: "en", languages: ["en", "de", "fr_CA", "pt-PT", "zh-Hans", "zh-Hant", "zh-HK", "sr", "sr-Latn"])

		#expect(table.localize("k", locale: Locale(identifier: identifier)) == expected)
	}

	@Test("A key in the source language is used before another region's text")
	func keyAsText() throws {
		let table = try table(["Color": ["en-GB": Fixture.plain("Colour")]])

		#expect(table.localize("Color", locale: Locale(identifier: "en-US")) == "Color")
		#expect(table.localize("Color", locale: Locale(identifier: "en-AU")) == "Colour")
	}
}
