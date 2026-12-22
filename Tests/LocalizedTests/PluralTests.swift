//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

struct PluralTests {

	/// The rule Localized has for an identifier, if any.
	private func rule(_ identifier: String) -> Plural.Rule? {
		.rule(for: Locale.Language(identifier: identifier))
	}

	/// The categories a rule selects for numbers that tell rules apart.
	private func categories(_ identifier: String) throws -> [Plural] {
		let rule = try #require(self.rule(identifier), "No rule for '\(identifier)'")
		return [0, 1, 2, 3, 5, 11, 12, 21, 22, 101, 111, 1_000_000].map(rule.category(for:))
	}

	/// The samples of `locale` that `rule` doesn't select correctly, e.g. "2 → other, expected few".
	private func mismatches(of rule: Plural.Rule, with locale: CLDR.Locale) -> [String] {
		Plural.allCases.flatMap { category in
			(locale.samples[category] ?? []).compactMap { count in
				let selected = rule.category(for: count)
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

	@Test("Every CLDR locale has a rule that selects the categories of its samples", arguments: CLDR.locales)
	func samples(locale: CLDR.Locale) throws {
		let rule = try #require(self.rule(locale.identifier), "No rule for '\(locale.identifier)'")
		let mismatches = mismatches(of: rule, with: locale)

		#expect(mismatches.isEmpty, "\(locale.identifier): \(mismatches.prefix(8).joined(separator: "; "))")
	}

	@Test("Foundation's locales resolve like CLDR", arguments: Locale.availableIdentifiers.sorted())
	func available(identifier: String) throws {
		let language = Locale.Language(identifier: identifier)
		let rule = Plural.Rule.rule(for: language)

		guard let expected = CLDR.locale(for: language) else {
			#expect(rule == nil, "\(identifier): CLDR has no rule, but Localized returns one")
			return
		}

		let found = try #require(rule, "\(identifier): CLDR uses '\(expected.identifier)', but Localized has no rule")
		let mismatches = mismatches(of: found, with: expected)

		#expect(mismatches.isEmpty, "\(identifier) (CLDR '\(expected.identifier)'): \(mismatches.prefix(8).joined(separator: "; "))")
	}

	// MARK: Lookup

	@Test("Regional identifiers use their language's rule", arguments: [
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
		let portuguese = try #require(rule("pt"))
		let portugueseEuropean = try #require(rule("pt-PT"))

		#expect(portuguese.category(for: 0) == .one)
		#expect(portugueseEuropean.category(for: 0) == .other)
	}

	@Test("Scripts don't change the rule", arguments: [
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

	@Test("Languages CLDR doesn't know have no rule", arguments: [
		"xx",
		"qaa",
	])
	func unknown(identifier: String) {
		#expect(rule(identifier) == nil)
	}

	@Test("Languages CLDR defines as other-only have a rule")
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
		let rule = try #require(self.rule(identifier))

		for count in [1, 2, 5, 22, 1_000_000] {
			#expect(rule.category(for: -count) == rule.category(for: count), "\(identifier): -\(count)")
		}
	}

	@Test("Int.min doesn't crash")
	func minimum() throws {
		let english = try #require(rule("en"))

		#expect(english.category(for: .min) == .other)
	}
}
