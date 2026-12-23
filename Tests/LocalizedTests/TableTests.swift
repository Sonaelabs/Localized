//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import Localized
import Testing

struct TableTests {

	private let table = Fixture.table("Test")
	private let regions = Fixture.table("Regions")

	private func locale(_ identifier: String) -> Locale {
		Locale(identifier: identifier)
	}

	/// An integer formatted like the table formats it, so expectations don't depend on ICU's separators.
	private func number(_ value: Int, _ identifier: String) -> String {
		value.formatted(.number.locale(locale(identifier)))
	}

	// MARK: Plain strings

	@Test("Plain strings use the requested language", arguments: [
		("en", "Welcome back"),
		("de", "Willkommen zurück"),
		("fr", "Bon retour"),
		("ja", "おかえりなさい"),
		("pl", "Witaj ponownie"),
	])
	func plain(identifier: String, expected: String) {
		#expect(table.localize("login.title", locale: locale(identifier)) == expected)
	}

	@Test("Text is returned as is, without escaping")
	func unescaped() {
		#expect(table.localize("text.escaping", locale: locale("en")) == "Studio “Ballsaal” & <Partners>")
	}

	// MARK: Arguments

	@Test("String arguments are inserted in order")
	func strings() {
		#expect(table.localize("people.remove", arguments: [.string("Alex")], locale: locale("de")) == "Alex entfernen")
	}

	@Test("Positional arguments follow their positions", arguments: [
		("en", "Moved Mixing to Studio A"),
		("de", "Mixing nach Studio A verschoben"),
		("ja", "MixingをStudio Aに移動しました"),
	])
	func positional(identifier: String, expected: String) {
		let arguments: [Argument] = [.string("Mixing"), .string("Studio A")]

		#expect(table.localize("booking.moved", arguments: arguments, locale: locale(identifier)) == expected)
	}

	@Test("Integers are formatted for the locale")
	func formatting() {
		#expect(table.localize("discount.percent", arguments: [.integer(1250)], locale: locale("en-US")) == "1,250% off")
		#expect(table.localize("discount.percent", arguments: [.integer(1250)], locale: locale("de-DE")) == "1.250 % Rabatt")
	}

	@Test("The region of the locale formats, its language translates")
	func regionalFormatting() {
		let austrian = table.localize("discount.percent", arguments: [.integer(1250)], locale: locale("de-AT"))

		#expect(austrian == "\(number(1250, "de-AT")) % Rabatt")
	}

	// MARK: Plurals

	@Test("An explicit zero wins over the plural rule", arguments: [
		("en", "No bookings"),
		("de", "Keine Buchungen"),
	])
	func zero(identifier: String, expected: String) {
		#expect(table.localize("booking.list.count", arguments: [.integer(0)], locale: locale(identifier)) == expected)
	}

	@Test("English and German select one and other", arguments: [
		("en", 1, "1 booking"),
		("en", 2, "2 bookings"),
		("de", 1, "1 Buchung"),
		("de", 3, "3 Buchungen"),
	])
	func oneOther(identifier: String, count: Int, expected: String) {
		#expect(table.localize("booking.list.count", arguments: [.integer(count)], locale: locale(identifier)) == expected)
	}

	@Test("Polish selects one, few and many", arguments: [
		(1, "1 rezerwacja"),
		(3, "3 rezerwacje"),
		(5, "5 rezerwacji"),
		(12, "12 rezerwacji"),
		(22, "22 rezerwacje"),
	])
	func polish(count: Int, expected: String) {
		#expect(table.localize("booking.list.count", arguments: [.integer(count)], locale: locale("pl")) == expected)
	}

	@Test("French selects one for 0 and 1, and many for millions")
	func french() {
		let french = locale("fr")

		#expect(table.localize("booking.list.count", arguments: [.integer(0)], locale: french) == "0 réservation")
		#expect(table.localize("booking.list.count", arguments: [.integer(2)], locale: french) == "2 réservations")
		#expect(table.localize("booking.list.count", arguments: [.integer(1_000_000)], locale: french) == "\(number(1_000_000, "fr")) de réservations")
	}

	@Test("Japanese always selects other")
	func japanese() {
		#expect(table.localize("booking.list.count", arguments: [.integer(1)], locale: locale("ja")) == "予約1件")
	}

	// MARK: Substitutions

	@Test("Substitutions select their variants independently", arguments: [
		("en", 1, 1, "1 session in 1 room"),
		("en", 3, 2, "3 sessions in 2 rooms"),
		("en", 1, 4, "1 session in 4 rooms"),
		("de", 2, 1, "2 Sessions in 1 Raum"),
	])
	func substitutions(identifier: String, sessions: Int, rooms: Int, expected: String) {
		let arguments: [Argument] = [.integer(sessions), .integer(rooms)]

		#expect(table.localize("production.summary", arguments: arguments, locale: locale(identifier)) == expected)
	}

	@Test("%arg is formatted for the locale")
	func substitutionFormatting() {
		let summary = table.localize("production.summary", arguments: [.integer(1250), .integer(2)], locale: locale("de-DE"))

		#expect(summary == "\(number(1250, "de-DE")) Sessions in 2 Räumen")
	}

	// MARK: Fallback

	@Test("An empty translation falls back to the source language")
	func emptyTranslation() {
		#expect(table.localize("booking.new", locale: locale("de")) == "New booking")
	}

	@Test("A missing translation falls back to the source language")
	func missingTranslation() {
		#expect(table.localize("login.legacy_hint", locale: locale("de")) == "Use your studio email")
	}

	@Test("A language the catalog doesn't have falls back to the source language")
	func unsupportedLanguage() {
		#expect(table.localize("login.title", locale: locale("it-IT")) == "Welcome back")
	}

	@Test("The source language fallback is formatted with the source language's locale")
	func fallbackFormatting() {
		let italian = table.localize("discount.percent", arguments: [.integer(1250)], locale: locale("it-IT"))

		#expect(italian == "\(number(1250, "en"))% off")
	}

	@Test("A key without a source localization is its own text")
	func keyAsText() {
		#expect(table.localize("Cancel", locale: locale("en")) == "Cancel")
		#expect(table.localize("Cancel", locale: locale("de")) == "Abbrechen")
	}

	@Test("A key without any localization is its own text")
	func keyWithoutLocalizations() {
		#expect(table.localize("app.name", locale: locale("de")) == "app.name")
	}

	// MARK: Matching

	@Test("Regional locales use their language", arguments: [
		("de-AT", "Willkommen zurück"),
		("de-CH", "Willkommen zurück"),
		("fr-CA", "Bon retour"),
		("en-AU", "Welcome back"),
	])
	func regional(identifier: String, expected: String) {
		#expect(table.localize("login.title", locale: locale(identifier)) == expected)
	}

	@Test("Locales match the catalog's regional and script variants", arguments: [
		("es-MX", "es-419"),
		("es-AR", "es-419"),
		("es-ES", "es"),
		("pt-BR", "pt-BR"),
		("pt-PT", "pt-PT"),
		("pt-AO", "pt-PT"),
		("zh-TW", "zh-Hant"),
		("zh-HK", "zh-Hant"),
		("zh-CN", "zh-Hans"),
		("zh-Hans", "zh-Hans"),
		("en-GB", "en-GB"),
		("de-AT", "de"),
	])
	func matching(identifier: String, expected: String) {
		#expect(regions.localize("language", locale: locale(identifier)) == expected)
	}

	@Test("Repeated lookups give the same result")
	func repeated() {
		let mexican = locale("es-MX")

		for _ in 0..<3 {
			#expect(regions.localize("language", locale: mexican) == "es-419")
		}
	}

	@Test("Concurrent lookups in different locales each get their own languages")
	func concurrent() async {
		let expectations = [
			("es-MX", "es-419"),
			("es-ES", "es"),
			("pt-AO", "pt-PT"),
			("zh-TW", "zh-Hant"),
			("de-AT", "de"),
			("en-AU", "en-GB"),
		]
		let regions = self.regions

		let mismatches = await withTaskGroup(of: String?.self) { group in
			for _ in 0..<20 {
				for (identifier, expected) in expectations {
					group.addTask {
						let result = regions.localize("language", locale: Locale(identifier: identifier))
						return result == expected ? nil : "\(identifier) → \(result), expected \(expected)"
					}
				}
			}

			var mismatches: [String] = []
			for await mismatch in group {
				if let mismatch {
					mismatches.append(mismatch)
				}
			}
			return mismatches
		}

		#expect(mismatches.isEmpty, "\(mismatches.prefix(5))")
	}

	@Test("A language the catalog doesn't have uses the source language, not another match")
	func noMatch() {
		#expect(regions.localize("language", locale: locale("fr-FR")) == "en")
	}

	// MARK: Scope

	@Test("Without a locale, the scoped locale is used")
	func scoped() {
		let title = Locale(identifier: "de-AT").withScope {
			table.localize("login.title")
		}

		#expect(title == "Willkommen zurück")
	}

	// MARK: Programming errors

	@Test("An unknown key stops in debug builds")
	func unknownKey() async {
		await #expect(processExitsWith: .failure) {
			_ = Fixture.table("Test").localize("no.such.key", locale: Locale(identifier: "en"))
		}
	}

	@Test("A missing argument stops in debug builds")
	func missingArgument() async {
		await #expect(processExitsWith: .failure) {
			_ = Fixture.table("Test").localize("people.remove", locale: Locale(identifier: "en"))
		}
	}

	@Test("An argument of the wrong type stops in debug builds")
	func wrongArgument() async {
		await #expect(processExitsWith: .failure) {
			_ = Fixture.table("Test").localize("people.remove", arguments: [.integer(1)], locale: Locale(identifier: "en"))
		}
	}

	@Test("Arguments for a key without a source localization stop in debug builds")
	func argumentsForKeyAsText() async {
		await #expect(processExitsWith: .failure) {
			_ = Fixture.table("Test").localize("Cancel", arguments: [.string("x")], locale: Locale(identifier: "en"))
		}
	}

	@Test("Localizing outside a scope without a locale stops in debug builds")
	func outsideScope() async {
		await #expect(processExitsWith: .failure) {
			_ = Fixture.table("Test").localize("login.title")
		}
	}
}
