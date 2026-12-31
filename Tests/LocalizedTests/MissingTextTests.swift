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
