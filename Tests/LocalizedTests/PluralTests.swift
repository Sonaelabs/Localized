//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

struct PluralTests {

	/// The plural rules Localized has for an identifier, if any.
	private func plural(_ identifier: String) -> Plural? {
		Plural(language: Locale.Language(identifier: identifier))
	}

	/// The categories a language selects for numbers that tell languages apart.
	private func categories(_ identifier: String) throws -> [Plural.Category] {
		let plural = try #require(self.plural(identifier), "No rules for '\(identifier)'")
		return [0, 1, 2, 3, 5, 11, 12, 21, 22, 101, 111, 1_000_000].map(plural.category(for:))
	}

	/// The samples of `locale` that `plural` doesn't select correctly, e.g. "2 → other, expected few".
	private func mismatches(of plural: Plural, with locale: CLDR.Locale) -> [String] {
		Plural.Category.allCases.flatMap { category in
			(locale.samples[category] ?? []).compactMap { count in
				let selected = plural.category(for: count)
				return selected == category ? nil : "\(count) → \(selected), expected \(category)"
			}
		}
	}

	// MARK: CLDR

	@Test("The plural rules are checked against CLDR 49")
	func version() {
		#expect(CLDR.version == "49", "plurals.json was updated: check the rules and update the version here")

		let all = Locale.availableIdentifiers
		print("->", all)
	}

	@Test("Every CLDR locale has rules that select the categories of its samples", arguments: CLDR.locales)
	func samples(locale: CLDR.Locale) throws {
		let plural = try #require(self.plural(locale.identifier), "No rules for '\(locale.identifier)'")
		let mismatches = mismatches(of: plural, with: locale)

		#expect(mismatches.isEmpty, "\(locale.identifier): \(mismatches.prefix(8).joined(separator: "; "))")
	}

	@Test("Languages have rules for the categories that CLDR selects for integers", arguments: CLDR.locales)
	func rules(locale: CLDR.Locale) throws {
		let plural = try #require(self.plural(locale.identifier))
		let expected = Plural.Category.allCases.filter { $0 != .other && locale.samples[$0]?.isEmpty == false }

		#expect(plural.rules.map(\.category) == expected, "\(locale.identifier)")
	}

	@Test("At most one rule of a language holds for an integer", arguments: CLDR.locales)
	func exclusive(locale: CLDR.Locale) throws {
		let plural = try #require(self.plural(locale.identifier))
		let counts = Array(0...1_000) + [2_000, 10_000, 40_000, 60_000, 80_000, 100_000, 1_000_000, 1_000_001, 1_100_000, 2_000_000]
		let overlaps = counts.filter { count in plural.rules.count { $0.holds(count) } > 1 }

		#expect(overlaps.isEmpty, "\(locale.identifier): \(overlaps.prefix(8))")
	}

	@Test("Foundation's locales resolve like CLDR", arguments: Locale.availableIdentifiers.sorted())
	func available(identifier: String) throws {
		let language = Locale.Language(identifier: identifier)
		let plural = Plural(language: language)

		guard let expected = CLDR.locale(for: language) else {
			#expect(plural == nil, "\(identifier): CLDR has no rules, but Localized returns some")
			return
		}

		let found = try #require(plural, "\(identifier): CLDR uses '\(expected.identifier)', but Localized has no rules")
		let mismatches = mismatches(of: found, with: expected)

		#expect(mismatches.isEmpty, "\(identifier) (CLDR '\(expected.identifier)'): \(mismatches.prefix(8).joined(separator: "; "))")
	}

	// MARK: Lookup

	@Test("Regional identifiers use their language's rules", arguments: [
		("de-AT", "de"),
		("de-CH", "de"),
		("en-AU", "en"),
		("pt-BR", "pt"),
		("fr-CA", "fr"),
	])
	func regional(identifier: String, language: String) throws {
		#expect(try categories(identifier) == categories(language))
	}

	@Test("European Portuguese differs from Portuguese at 0")
	func portugueseEuropean() throws {
		let portuguese = try #require(plural("pt"))
		let portugueseEuropean = try #require(plural("pt-PT"))

		#expect(portuguese.category(for: 0) == .one)
		#expect(portugueseEuropean.category(for: 0) == .other)
	}

	@Test("Scripts don't change the rules", arguments: [
		("zh-Hant-TW", "zh"),
		("zh-Hans", "zh"),
		("kok-Latn", "kok"),
		("sr-Latn", "sr"),
	])
	func scripts(identifier: String, language: String) throws {
		#expect(try categories(identifier) == categories(language))
	}

	@Test("Identifiers are matched regardless of case and separator", arguments: [
		"DE-at",
		"de_AT",
		"de-at",
	])
	func spelling(identifier: String) throws {
		#expect(try categories(identifier) == categories("de"))
	}

	@Test("Languages CLDR doesn't know have no rules", arguments: [
		"xx",
		"qaa",
	])
	func unknown(identifier: String) {
		#expect(plural(identifier) == nil)
	}

	@Test("Languages CLDR defines as other-only have rules")
	func otherOnly() throws {
		#expect(try categories("ja").allSatisfy { $0 == .other })
	}

	// MARK: Counts

	@Test("Negative counts select like their absolute value", arguments: [
		"en",
		"pl",
		"ru",
	])
	func negative(identifier: String) throws {
		let plural = try #require(self.plural(identifier))

		for count in [1, 2, 5, 22, 1_000_000] {
			#expect(plural.category(for: -count) == plural.category(for: count), "\(identifier): -\(count)")
		}
	}

	@Test("Int.min doesn't crash")
	func minimum() throws {
		let english = try #require(plural("en"))

		#expect(english.category(for: .min) == .other)
	}
}
