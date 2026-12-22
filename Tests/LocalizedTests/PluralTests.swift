//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

struct PluralTests {

	/// The rule Localized uses for an identifier.
	private func rule(_ identifier: String) -> Plural.Rule {
		let language = Locale.Language(identifier: identifier)
		return .init(for: language)
	}

	/// The categories a rule selects for numbers that tell rules apart.
	private func categories(_ identifier: String) -> [Plural] {
		let rule = self.rule(identifier)
		return [0, 1, 2, 3, 5, 11, 12, 21, 22, 101, 111, 1_000_000].map(rule.category(for:))
	}

	// MARK: CLDR

	@Test("The plural rules are checked against CLDR 49")
	func version() {
		#expect(CLDR.version == "49", "plurals.json was updated: check the rules and update the version here")
	}

	@Test("Every CLDR locale selects the categories of its samples", arguments: CLDR.locales)
	func samples(locale: CLDR.Locale) {
		let rule = self.rule(locale.identifier)
		var mismatches: [String] = []

		for category in Plural.allCases {
			for count in locale.samples[category] ?? [] {
				let selected = rule.category(for: count)
				if selected != category {
					mismatches.append("\(count) → \(selected), expected \(category)")
				}
			}
		}

		#expect(mismatches.isEmpty, "\(locale.identifier): \(mismatches.prefix(8).joined(separator: "; "))")
	}

	// MARK: Lookup

	@Test("Regional identifiers use their language's rule", arguments: [
		("de-AT", "de"),
		("de-CH", "de"),
		("en-AU", "en"),
		("pt-BR", "pt"),
		("fr-CA", "fr"),
	])
	func regional(identifier: String, language: String) {
		#expect(categories(identifier) == categories(language))
	}

	@Test("European Portuguese differs from Portuguese at 0")
	func portugueseEuropean() {
		#expect(rule("pt").category(for: 0) == .one)
		#expect(rule("pt-PT").category(for: 0) == .other)
	}

	@Test("Scripts don't change the rule", arguments: [
		("zh-Hant-TW", "zh"),
		("zh-Hans", "zh"),
		("kok-Latn", "kok"),
		("sr-Latn", "sr"),
	])
	func scripts(identifier: String, language: String) {
		#expect(categories(identifier) == categories(language))
	}

	@Test("Identifiers are matched regardless of case and separator", arguments: [
		"DE-at",
		"de_AT",
		"de-at",
	])
	func spelling(identifier: String) {
		#expect(categories(identifier) == categories("de"))
	}

	@Test("Unknown languages select other")
	func unknown() {
		#expect(categories("xx").allSatisfy { $0 == .other })
	}

	// MARK: Counts

	@Test("Negative counts select like their absolute value", arguments: [
		"en",
		"pl",
		"ru",
	])
	func negative(identifier: String) {
		let rule = self.rule(identifier)

		for count in [1, 2, 5, 22, 1_000_000] {
			#expect(rule.category(for: -count) == rule.category(for: count), "\(identifier): -\(count)")
		}
	}

	@Test("Int.min doesn't crash")
	func minimum() {
		#expect(rule("en").category(for: .min) == .other)
	}
}
