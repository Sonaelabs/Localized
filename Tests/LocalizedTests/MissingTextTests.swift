//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

struct MissingTextTests {

	/// The missing texts of key `k`. A second key with text in every language adds `languages` to the catalog.
	///
	/// - Parameter untranslatable: Whether `k` is marked "Don't translate".
	private func missing(source: String = "en", languages: [String] = [], untranslatable: Bool = false, _ localizations: [String: String]) throws -> [String] {
		let all = Set(languages + [source]).union(localizations.keys)
		let complete = Dictionary(uniqueKeysWithValues: all.map { ($0, Fixture.plain("x")) })
		let marked: Set = untranslatable ? ["k"] : []
		return try Fixture.catalog(source: source, untranslatable: marked, ["complete": complete, "k": localizations]).missingTexts.map(\.description)
	}

	// MARK: Translations

	@Test("Reports languages that only other keys have")
	func missingTranslation() throws {
		#expect(try missing(languages: ["de", "fr"], ["en": Fixture.plain("Rooms"), "de": Fixture.plain("Räume")]) == [
			"'k' (fr): The translation is missing",
		])
	}

	@Test("Reports empty translations", arguments: [
		Fixture.plain(""),
		Fixture.plural([.one: "%lld Raum", .other: ""]),
		Fixture.substituted("", name: "rooms", [.one: "%arg Raum", .other: "%arg Räume"]),
	])
	func emptyTranslation(localization: String) throws {
		#expect(try missing(["en": Fixture.plain("Rooms"), "de": localization]) == ["'k' (de): The translation is empty"])
	}

	@Test("Reports languages that are empty everywhere")
	func emptyLanguage() throws {
		let catalog = try Fixture.catalog([
			"a": ["en": Fixture.plain("A"), "de": Fixture.plain("")],
			"b": ["en": Fixture.plain("B")],
		])

		#expect(catalog.missingTexts.map(\.description) == [
			"'a' (de): The translation is empty",
			"'b' (de): The translation is missing",
		])
	}

	// MARK: Parents

	@Test("A parent's text is enough", arguments: [
		("en-GB", "en"), ("en-AU", "en-GB"), ("es-MX", "es-419"), ("es-419", "es"), ("pt-AO", "pt-PT"), ("pt-PT", "pt-BR"), ("zh-HK", "zh-Hant"),
	])
	func parent(language: String, parent: String) throws {
		var localizations = ["en": Fixture.plain("x")]
		localizations[parent] = Fixture.plain("x")
		#expect(try missing(languages: [language], localizations).isEmpty)

		localizations[language] = Fixture.plain("")
		#expect(try missing(localizations).isEmpty)
	}

	@Test("The source language isn't enough, nor is a sibling or a child", arguments: [("de", "en"), ("zh-Hant", "zh-Hans"), ("es", "es-419")])
	func notParent(language: String, other: String) throws {
		var localizations = ["en": Fixture.plain("x")]
		localizations[other] = Fixture.plain("x")

		#expect(try missing(languages: [language], localizations) == [
			"'k' (\(language)): The translation is missing",
		])
	}

	@Test("An empty parent isn't enough")
	func emptyParent() throws {
		#expect(try missing(languages: ["es-419"], ["en": Fixture.plain("x"), "es": Fixture.plain("")]) == [
			"'k' (es): The translation is empty",
			"'k' (es-419): The translation is missing",
		])
	}

	// MARK: Source language

	@Test("A key without source text is reported once")
	func missingSource() throws {
		#expect(try missing(languages: ["de", "fr"], [:]) == ["'k' (en): The source text is missing"])
		#expect(try missing(languages: ["de", "fr"], ["de": Fixture.plain("Räume")]) == ["'k' (en): The source text is missing"])
		#expect(try missing(languages: ["de", "fr"], ["en": Fixture.plain("")]) == ["'k' (en): The source text is empty"])
	}

	@Test("A regional source language needs its own text")
	func regionalSource() throws {
		#expect(try missing(source: "en-GB", ["en": Fixture.plain("x")]) == ["'k' (en-GB): The source text is missing"])
	}

	// MARK: Don't translate

	@Test("A key marked \"Don't translate\" without source text is reported once", arguments: [[], ["de", "fr"]])
	func untranslatableWithoutSource(languages: [String]) throws {
		#expect(try missing(languages: languages, untranslatable: true, [:]) == ["'k' (en): The source text is missing"])
		#expect(try missing(languages: languages, untranslatable: true, ["en": Fixture.plain("")]) == ["'k' (en): The source text is empty"])
	}

	@Test("Only the source text of a key marked \"Don't translate\" is reported")
	func untranslatableWithSource() throws {
		#expect(try missing(languages: ["de", "fr"], untranslatable: true, ["en": Fixture.plain("Sonae")]).isEmpty)
		#expect(try missing(languages: ["de"], untranslatable: true, ["en": Fixture.plural([.other: "%lld rooms"])]).isEmpty)
	}

	// MARK: Plurals

	@Test("Reports the plural variants a language needs")
	func missingVariants() throws {
		#expect(try missing([
			"en": Fixture.plural([.other: "%lld rooms"]),
			"ja": Fixture.plural([.other: "%lld室"]),
			"pl": Fixture.plural([.one: "%lld pokój", .few: "", .other: "%lld pokoju"]),
		]) == [
			"'k' (en): The plural variant 'one' is missing",
			"'k' (pl): The plural variant 'few' is empty",
			"'k' (pl): The plural variant 'many' is missing",
		])
	}

	@Test("An explicit 'zero' is optional, but not empty")
	func zero() throws {
		#expect(try missing(["en": Fixture.plural([.one: "%lld room", .other: "%lld rooms"])]).isEmpty)
		#expect(try missing(["en": Fixture.plural([.zero: "", .one: "%lld room", .other: "%lld rooms"])]) == [
			"'k' (en): The plural variant 'zero' is empty",
		])
	}

	@Test("Reports the plural variants of substitutions")
	func substitutionVariants() throws {
		#expect(try missing(["en": Fixture.substituted("%#@rooms@", name: "rooms", [.other: ""])]) == [
			"'k' (en): The substitution 'rooms': the plural variant 'one' is missing",
			"'k' (en): The substitution 'rooms': the plural variant 'other' is empty",
		])
	}

	// MARK: Single texts for plurals

	private let rooms = Fixture.plural([.one: "%lld room", .other: "%lld rooms"])

	/// The JSON of a text about rooms and guests with a substitution for each.
	private func roomsAndGuests(_ value: String) -> String {
		func substitution(_ argNum: Int) -> String {
			let variants = #""one": \#(Fixture.plain("%arg x")), "other": \#(Fixture.plain("%arg y"))"#
			return #"{ "argNum": \#(argNum), "formatSpecifier": "lld", "variations": { "plural": { \#(variants) } } }"#
		}
		return #"{ "stringUnit": { "value": "\#(value)" }, "substitutions": { "rooms": \#(substitution(1)), "guests": \#(substitution(2)) } }"#
	}

	@Test("Reports a single text once if the source text has plural variants", arguments: [
		("de", "%lld Räume"), ("de", "Räume: %lld"), ("de", "%(rooms)lld Räume"), ("pl", "%lld pokoi"), ("en-GB", "%lld rooms"),
	])
	func singleText(language: String, text: String) throws {
		#expect(try missing(["en": rooms, language: Fixture.plain(text)]) == [
			"'k' (\(language)): Argument 1 has plural variants in en, but not in \(language)",
		])
	}

	@Test("The same text in each variant isn't reported")
	func sameVariants() throws {
		#expect(try missing(["en": rooms, "de": Fixture.plural([.one: "Räume: %lld", .other: "Räume: %lld"])]).isEmpty)
	}

	@Test("Variants without the ones a language needs are only reported as missing")
	func onlyOther() throws {
		#expect(try missing(["en": rooms, "de": Fixture.plural([.other: "%lld Räume"])]) == [
			"'k' (de): The plural variant 'one' is missing",
		])
	}

	@Test("Reports a single text for a substitution")
	func singleTextForSubstitution() throws {
		let source = Fixture.substituted("%2$@: %1$#@rooms@", name: "rooms", [.one: "%arg room", .other: "%arg rooms"])

		#expect(try missing(["en": source, "de": Fixture.plain("%2$@: %1$lld Räume")]) == [
			"'k' (de): Argument 1 has plural variants in en, but not in de",
		])
		#expect(try missing(["en": source, "de": Fixture.plural([.one: "%1$lld Raum: %2$@", .other: "%1$lld Räume: %2$@"])]).isEmpty)
	}

	@Test("Reports each number without variants", arguments: [
		("%#@rooms@, %#@guests@", []),
		("%#@rooms@, %lld Gäste", [2]),
		("%lld Räume, %#@guests@", [1]),
		("%2$lld Gäste, %1$lld Räume", [1, 2]),
		("%#@rooms@", []),
	])
	func severalNumbers(text: String, reported: [Int]) throws {
		#expect(try missing(["en": roomsAndGuests("%#@rooms@, %#@guests@"), "de": roomsAndGuests(text)]) == reported.map {
			"'k' (de): Argument \($0) has plural variants in en, but not in de"
		})
	}

	@Test("Reports a number that a translation shows in the variants of another one")
	func numberInVariants() throws {
		let translation = Fixture.plural([.one: "%1$lld Raum, %2$lld Gäste", .other: "%1$lld Räume, %2$lld Gäste"])

		#expect(try missing(["en": roomsAndGuests("%#@rooms@, %#@guests@"), "de": translation]) == [
			"'k' (de): Argument 2 has plural variants in en, but not in de",
		])
	}

	@Test("Languages that need no variants can have a single text", arguments: ["ja", "zh-Hans", "tlh"])
	func languageWithoutVariants(language: String) throws {
		#expect(try missing(["en": rooms, language: Fixture.plain("%lld x")]).isEmpty)
	}

	@Test("Translations can leave out the number")
	func withoutNumber() throws {
		#expect(try missing(["en": rooms, "de": Fixture.plain("Räume")]).isEmpty)
	}

	@Test("Single texts of keys marked \"Don't translate\" aren't reported")
	func untranslatableSingleText() throws {
		#expect(try missing(untranslatable: true, ["en": rooms, "de": Fixture.plain("%lld Räume")]).isEmpty)
	}

	@Test("A number without variants in the source text needs none")
	func sourceWithoutVariants() throws {
		#expect(try missing(["en": Fixture.plain("Rooms: %lld"), "de": Fixture.plain("%lld Räume")]).isEmpty)
		#expect(try missing([
			"en": Fixture.plural([.one: "%lld room on floor %lld", .other: "%lld rooms on floor %lld"]),
			"de": Fixture.plural([.one: "%lld Raum in Etage %lld", .other: "%lld Räume in Etage %lld"]),
		]).isEmpty)
	}

	// MARK: Fixture

	@Test("Reports the gaps of a catalog from Xcode, including keys marked \"Don't translate\"")
	func fixture() throws {
		let catalog = try JSONDecoder().decode(Catalog.self, from: Fixture.data(for: "Test"))
		let missing = catalog.missingTexts

		#expect(catalog.strings["app.name"]?.shouldTranslate == false)
		#expect(missing.filter { $0.key == "app.name" }.map(\.description) == ["'app.name' (en): The source text is missing"])
		#expect(missing.filter { $0.key == "Cancel" }.map(\.description) == ["'Cancel' (en): The source text is missing"])
		#expect(missing.filter { $0.key == "booking.new" }.map(\.description) == [
			"'booking.new' (de): The translation is empty",
			"'booking.new' (fr): The translation is missing",
			"'booking.new' (ja): The translation is missing",
			"'booking.new' (pl): The translation is missing",
		])
		#expect(!missing.contains { $0.key == "booking.list.count" || $0.key == "login.title" })
	}
}
