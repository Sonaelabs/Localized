//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

struct ProblemTests {

	/// The problems of a catalog file with source language `en`, loaded from a bundle.
	///
	/// - Parameter strings: The JSON of each key.
	private func problems(_ strings: [String: String]) throws -> [String] {
		let folder = FileManager.default.temporaryDirectory.appending(path: "ProblemTests-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		defer {
			try? FileManager.default.removeItem(at: folder)
		}

		let entries = strings.map { #""\#($0)": \#($1)"# }.joined(separator: ", ")
		let json = #"{ "sourceLanguage": "en", "version": "1.0", "strings": { \#(entries) } }"#
		try Data(json.utf8).write(to: folder.appending(path: "Texts.xcstrings"))

		let bundle = try #require(Bundle(url: folder))
		return Table.problems(in: "Texts", bundle: bundle)
	}

	/// The JSON of a key with a localization per language.
	private func entry(_ localizations: [String: String]) -> String {
		let localizations = localizations.map { #""\#($0)": \#($1)"# }.joined(separator: ", ")
		return #"{ "localizations": { \#(localizations) } }"#
	}

	@Test("A catalog without problems returns an empty list")
	func complete() throws {
		#expect(try problems([
			"booking": entry(["en": Fixture.plain("%@ in %@"), "de": Fixture.plain("%2$@: %1$@"), "ja": Fixture.plain("%@、%@")]),
			"rooms": entry([
				"en": Fixture.plural([.one: "%lld room", .other: "%lld rooms"]),
				"de": Fixture.plural([.one: "%lld Raum", .other: "%lld Räume"]),
				"ja": Fixture.plural([.other: "%lld室"]),
			]),
		]).isEmpty)
	}

	@Test("Returns mistakes first, then missing texts, each sorted by key and language")
	func everything() throws {
		#expect(try problems([
			"booking": entry(["en": Fixture.plain("Hi %@"), "de": Fixture.plain("Hallo %lld"), "fr": Fixture.plain("Salut %@")]),
			"cancel": entry(["en": Fixture.plain("Cancel"), "de": Fixture.plain("Abbrechen")]),
			"greeting": entry(["en": Fixture.plain("Hello"), "de": Fixture.plain(""), "fr": Fixture.plain("Bonjour")]),
			"rooms": entry([
				"en": Fixture.plural([.one: "%lld room", .other: "%lld rooms"]),
				"de": Fixture.plural([.other: "%lld Räume"]),
				"fr": Fixture.plural([.one: "%lld salle", .many: "%lld de salles", .other: "%lld salles"]),
			]),
		]) == [
			"'booking' (de): Argument 1 is an integer, but a string in en",
			"'cancel' (fr): The translation is missing",
			"'greeting' (de): The translation is empty",
			"'rooms' (de): The plural variant 'one' is missing",
		])
	}

	@Test("Returns single texts for plurals")
	func singleText() throws {
		#expect(try problems([
			"rooms": entry(["en": Fixture.plural([.one: "%lld room", .other: "%lld rooms"]), "de": Fixture.plain("%lld Räume")]),
		]) == ["'rooms' (de): Argument 1 has plural variants in en, but not in de"])
	}

	@Test("Returns swapped names like the warnings")
	func swappedNames() throws {
		#expect(try problems([
			"summary": entry(["en": Fixture.plain("%(guest)@ booked %(room)@"), "de": Fixture.plain("%(room)@: %(guest)@")]),
		]) == [
			"'summary' (de): Argument 1 is called 'room', but 'room' is argument 2 in en",
			"'summary' (de): Argument 2 is called 'guest', but 'guest' is argument 1 in en",
		])
	}

	@Test("Returns texts in a spelling that isn't used", arguments: [("pt", "pt-BR"), ("zh-Hant", "zh-TW")])
	func ignoredSpelling(used: String, ignored: String) throws {
		#expect(try problems([
			"a": entry(["en": Fixture.plain("A"), used: Fixture.plain("A"), ignored: Fixture.plain("A")]),
			"b": entry(["en": Fixture.plain("B"), ignored: Fixture.plain("B")]),
		]) == [
			"'a' (\(ignored)): The translation is ignored, because the catalog also has \(used)",
			"'b' (\(ignored)): The translation is ignored, because the catalog also has \(used)",
			"'b' (\(used)): The translation is missing",
		])
	}

	@Test("Languages that no key has aren't a problem")
	func someLanguages() throws {
		#expect(try problems([
			"cancel": entry(["en": Fixture.plain("Cancel"), "de": Fixture.plain("Abbrechen")]),
			"greeting": entry(["en": Fixture.plain("Hello"), "de": Fixture.plain("Hallo")]),
		]).isEmpty)
	}

	@Test("Keys marked \"Don't translate\" aren't missing")
	func untranslatable() throws {
		#expect(try problems([
			"app.name": #"{ "shouldTranslate": false, "localizations": { "en": \#(Fixture.plain("Localized")) } }"#,
			"greeting": entry(["en": Fixture.plain("Hello"), "de": Fixture.plain("Hallo")]),
		]).isEmpty)
	}

	@Test("Keys marked \"Don't translate\" need a source text")
	func untranslatableWithoutSource() throws {
		#expect(try problems([
			"Sonae": #"{ "shouldTranslate": false }"#,
			"greeting": entry(["en": Fixture.plain("Hello"), "de": Fixture.plain("Hallo")]),
		]) == ["'Sonae' (en): The source text is missing"])
	}

	@Test("The state of a text doesn't matter")
	func needsReview() throws {
		#expect(try problems([
			"greeting": entry(["en": Fixture.plain("Hello"), "de": #"{ "stringUnit": { "state": "needs_review", "value": "Hallo" } }"#]),
		]).isEmpty)
	}
}
