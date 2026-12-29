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

	@Test("Reports every issue, sorted by key and language")
	func sorted() throws {
		let catalog = try Fixture.catalog([
			"b": ["en": Fixture.plain("%arg")],
			"a": ["en": Fixture.plain("x"), "pl": Fixture.plain("%@"), "de": Fixture.plain("%@")],
		])

		#expect(catalog.issues.map { "\($0.key) \($0.language)" } == ["a de", "a pl", "b en"])
	}
}
