//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

struct ValidationTests {

	/// The issues of a catalog with source language `en` and the key `k`.
	private func issues(_ localizations: [String: String]) throws -> [String] {
		try Fixture.catalog(["k": localizations]).issues.map(\.description)
	}

	// MARK: Valid

	@Test("The fixtures are valid", arguments: ["Test", "Regions", "Xcode"])
	func fixtures(name: String) throws {
		let catalog = try JSONDecoder().decode(Catalog.self, from: Fixture.data(for: name))

		#expect(catalog.issues.isEmpty)
	}

	@Test("Missing and empty translations are valid")
	func untranslated() throws {
		#expect(try issues(["en": Fixture.plain("Hi %@"), "de": Fixture.plain("")]).isEmpty)
		#expect(try issues(["en": Fixture.plural([.other: "%lld"]), "de": Fixture.plural([.one: "", .other: ""])]).isEmpty)
		#expect(try issues(["en": Fixture.plural([.one: "", .other: "%lld rooms"])]).isEmpty)
		#expect(try issues(["de": Fixture.plain("Hallo %@")]).isEmpty)
		#expect(try issues(["en": Fixture.plain(""), "de": Fixture.plain("Hallo %@")]).isEmpty)
	}

	@Test("Keys without text in the source language aren't checked")
	func withoutSource() throws {
		#expect(try issues(["de": Fixture.plain("%arg")]).isEmpty)
		#expect(try issues(["en": Fixture.plain(""), "de": Fixture.plain("%arg")]).isEmpty)
	}

	@Test("Translations may reorder and leave out arguments")
	func reordered() throws {
		#expect(try issues(["en": Fixture.plain("%1$@ has %2$lld"), "de": Fixture.plain("%2$lld für %1$@"), "ja": Fixture.plain("%2$lld")]).isEmpty)
	}

	@Test("Translations may differ in shape if the arguments agree")
	func shapes() throws {
		#expect(try issues([
			"en": Fixture.substituted("%1$#@rooms@ for %2$@", name: "rooms", [.one: "%arg room", .other: "%arg rooms"]),
			"ja": Fixture.plain("%2$@: %1$lld"),
		]).isEmpty)
	}

	// MARK: Within a localization

	@Test("Reports plurals without an integer in 'other'")
	func pluralWithoutInteger() throws {
		#expect(try issues(["en": Fixture.plural([.one: "one", .other: "several"])]) == [
			"'k' (en): The plural variant 'other' has no %lld, so nothing selects the variant",
		])
	}

	@Test("Reports variants that read an argument with different types")
	func conflictingVariants() throws {
		// Without %lld, the sequential %@ of `one` reads the count.
		#expect(try issues(["en": Fixture.plural([.one: "One room in %@", .other: "%lld rooms in %@"])]) == [
			"'k' (en): Argument 1 is used as both a string and an integer",
		])
	}

	@Test("Reports undefined substitutions")
	func undefinedSubstitution() throws {
		#expect(try issues(["en": Fixture.plain("%#@rooms@")]) == ["'k' (en): The substitution 'rooms' isn't defined"])
		#expect(try issues(["en": Fixture.substituted("%#@romos@", name: "rooms", [.other: "%arg"])]) == ["'k' (en): The substitution 'romos' isn't defined"])
	}

	@Test("Reports %arg outside a substitution")
	func argumentOutsideSubstitution() throws {
		#expect(try issues(["en": Fixture.plain("%arg rooms")]) == ["'k' (en): %arg is used outside a substitution"])
	}

	@Test("Reports arguments the source text skips", arguments: [
		("%1$@ and %3$@", 2),
		("%2$@", 1),
		("%1$@ and %1000000$@", 2),
	])
	func skippedArgument(text: String, position: Int) throws {
		#expect(try issues(["en": Fixture.plain(text)]) == ["'k' (en): Argument \(position) is skipped, so its type is unknown"])
	}

	@Test("Reports arguments a substitution skips")
	func skippedBySubstitution() throws {
		#expect(try issues(["en": Fixture.substituted("%#@rooms@", name: "rooms", argNum: 2, [.other: "%arg rooms"])]) == [
			"'k' (en): Argument 1 is skipped, so its type is unknown",
		])
	}

	// MARK: Between languages

	@Test("Reports arguments of another type than in the source language")
	func typeMismatch() throws {
		#expect(try issues(["en": Fixture.plain("Hi %@"), "de": Fixture.plain("Hallo %lld")]) == [
			"'k' (de): Argument 1 is an integer, but a string in en",
		])
	}

	@Test("Reports arguments the source language doesn't have")
	func additionalArgument() throws {
		#expect(try issues(["en": Fixture.plain("Hi %@"), "de": Fixture.plain("Hallo %@ %@")]) == [
			"'k' (de): Argument 2 doesn't exist in en",
		])
	}

	@Test("Reports names that belong to another argument in the source language")
	func swappedNames() throws {
		let errors = [
			"'k' (de): Argument 1 is called 'room', but 'room' is argument 2 in en",
			"'k' (de): Argument 2 is called 'guest', but 'guest' is argument 1 in en",
		]

		#expect(try issues(["en": Fixture.plain("%(guest)@ booked %(room)@"), "de": Fixture.plain("%(room)@: %(guest)@")]) == errors)
		// The types are wrong too, but only because of the names.
		#expect(try issues(["en": Fixture.plain("%(guest)@ booked %(room)lld"), "de": Fixture.plain("%(room)lld: %(guest)@")]) == errors)
	}

	@Test("Names are only an error if they belong to another argument", arguments: [
		"%2$(room)@: %1$(guest)@",
		"%(guest)@: %(room)@",
		"%(gast)@: %(raum)@",
		"%@: %@",
		"%2$(room)@",
	])
	func validNames(translation: String) throws {
		#expect(try issues(["en": Fixture.plain("%(guest)@ booked %(room)@"), "de": Fixture.plain(translation)]).isEmpty)
	}

	@Test("Reports a name that a translation repeats without a position")
	func repeatedName() throws {
		#expect(try issues(["en": Fixture.plain("%(guest)@ booked %(room)@"), "de": Fixture.plain("%(guest)@, %(room)@, %(guest)@")]) == [
			"'k' (de): Argument 3 is called 'guest', but 'guest' is argument 1 in en",
		])
	}

	@Test("Reports names that are only swapped in one plural variant")
	func swappedInVariant() throws {
		#expect(try issues([
			"en": Fixture.plural([.one: "%(guest)@, %(room)@: %(count)lld", .other: "%(guest)@, %(room)@: %(count)lld"]),
			"de": Fixture.plural([.one: "%(guest)@, %(room)@: %(count)lld", .other: "%(room)@, %(guest)@: %(count)lld"]),
		]) == [
			"'k' (de): Argument 1 is called 'room', but 'room' is argument 2 in en",
			"'k' (de): Argument 2 is called 'guest', but 'guest' is argument 1 in en",
		])
	}

	// MARK: Spellings

	@Test("Empty texts in a spelling that isn't used aren't reported")
	func emptyIgnoredSpelling() throws {
		#expect(try issues(["en": Fixture.plain("x"), "pt": Fixture.plain("x"), "pt-BR": Fixture.plain("")]).isEmpty)
	}

	@Test("Different languages aren't spellings of the same one", arguments: [("pt-BR", "pt-PT"), ("zh-Hans", "zh-Hant"), ("es", "es-419")])
	func differentLanguages(first: String, second: String) throws {
		#expect(try issues(["en": Fixture.plain("x"), first: Fixture.plain("x"), second: Fixture.plain("x")]).isEmpty)
	}

	@Test("Keys without source text don't report ignored texts")
	func ignoredWithoutSource() throws {
		#expect(try issues(["pt": Fixture.plain("x"), "pt-BR": Fixture.plain("x")]).isEmpty)
	}

	@Test("The spelling of the source language is used")
	func ignoredSourceSpelling() throws {
		let catalog = try Fixture.catalog(source: "en-US", ["k": ["en-US": Fixture.plain("x"), "en": Fixture.plain("x")]])

		#expect(catalog.problems.map(\.description) == [
			"'k' (en): The translation is ignored, because the catalog also has en-US",
		])
	}

	// MARK: All issues

	@Test("Only swapped names are errors")
	func severity() throws {
		let catalog = try Fixture.catalog([
			"a": ["en": Fixture.plain("%(guest)@ booked %(room)@"), "de": Fixture.plain("%(room)@: %(guest)@ %@")],
			"b": ["en": Fixture.plain("%arg"), "de": Fixture.plain("x")],
			"c": ["en": Fixture.plain("%@"), "de": Fixture.plain("%lld"), "ja": Fixture.plain("")],
		])

		#expect(catalog.problems.map { "\($0.key) \($0.language) \($0.severity)" } == [
			"a de error", "a de error", "a de warning", "b en warning", "c de warning",
			"a ja warning", "b ja warning", "c ja warning",
		])
	}

	@Test("Reports every issue, sorted by key and language")
	func sorted() throws {
		let catalog = try Fixture.catalog([
			"b": ["en": Fixture.plain("%arg")],
			"a": ["en": Fixture.plain("x"), "pl": Fixture.plain("%@"), "de": Fixture.plain("%@")],
		])

		#expect(catalog.issues.map { "\($0.key) \($0.language)" } == ["a de", "a pl", "b en"])
	}
}
