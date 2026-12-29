//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

@testable import Localized
import Testing

struct ParameterTests {

	/// The parameters of a key with these localizations, e.g. "user: a string". `nil` if there's no
	/// code to generate.
	private func parameters(_ localizations: [String: String]) throws -> [String]? {
		try Fixture.catalog(["k": localizations]).parameters(of: "k")?.map { "\($0.name ?? "_"): \($0.kind.rawValue)" }
	}

	// MARK: Types and order

	@Test("Texts without placeholders have no parameters", arguments: ["Hello", "100 %%"])
	func none(text: String) throws {
		#expect(try parameters(["en": Fixture.plain(text)]) == [])
	}

	@Test("Parameters are in argument order, not in the order of the text")
	func order() throws {
		#expect(try parameters(["en": Fixture.plain("%@ has %lld")]) == ["_: a string", "_: an integer"])
		#expect(try parameters(["en": Fixture.plain("%2$@ has %1$lld")]) == ["_: an integer", "_: a string"])
	}

	@Test("An argument used twice is one parameter")
	func repeated() throws {
		#expect(try parameters(["en": Fixture.plain("%1$@, %2$lld, %1$@")]) == ["_: a string", "_: an integer"])
	}

	@Test("Plurals have the parameters of all variants")
	func plural() throws {
		#expect(try parameters(["en": Fixture.plural([.one: "One room", .other: "%1$lld rooms for %2$@"])]) == ["_: an integer", "_: a string"])
	}

	// MARK: Names

	@Test("Placeholders name their parameter")
	func names() throws {
		#expect(try parameters(["en": Fixture.plain("%(user)@ has %(count)lld in %@")]) == ["user: a string", "count: an integer", "_: a string"])
	}

	@Test("Substitutions name their parameter")
	func substitution() throws {
		#expect(try parameters([
			"en": Fixture.substituted("%1$(user)@ has %2$#@rooms@", name: "rooms", argNum: 2, [.one: "%arg room", .other: "%arg rooms"]),
		]) == ["user: a string", "rooms: an integer"])
	}

	@Test("The first name of an argument counts")
	func firstName() throws {
		#expect(try parameters(["en": Fixture.plain("%1$@, %1$(first)@, %1$(second)@")]) == ["first: a string"])
	}

	// MARK: Languages

	@Test("Only the source language counts")
	func source() throws {
		#expect(try parameters(["en": Fixture.plain("Hi %(user)@"), "de": Fixture.plain("Hallo %(name)@ %lld")]) == ["user: a string"])
	}

	// MARK: Without parameters

	@Test("Keys without text in the source language have none")
	func withoutSource() throws {
		#expect(try parameters([:]) == nil)
		#expect(try parameters(["en": Fixture.plain("")]) == nil)
		#expect(try parameters(["de": Fixture.plain("Hallo %@")]) == nil)
		#expect(try Fixture.catalog([:]).parameters(of: "k") == nil)
	}

	@Test("Keys whose source text has a mistake have none", arguments: [
		Fixture.plain("%1$@ and %3$@"),
		Fixture.plain("%1$@ and %1$lld"),
		Fixture.plain("%arg rooms"),
		Fixture.plain("%#@rooms@"),
		Fixture.plural([.one: "One room", .other: "Rooms"]),
	])
	func mistakes(localization: String) throws {
		#expect(try parameters(["en": localization]) == nil)
		#expect(try !Fixture.catalog(["k": ["en": localization]]).issues.isEmpty)
	}

	@Test("Mistakes in translations don't matter")
	func mistakesInTranslation() throws {
		#expect(try parameters(["en": Fixture.plain("Hi %@"), "de": Fixture.plain("Hallo %lld")]) == ["_: a string"])
	}
}
