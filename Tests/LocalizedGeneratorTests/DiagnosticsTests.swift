//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import Localized
@testable import LocalizedGenerator
import Testing

struct DiagnosticsTests {

	/// The messages for a catalog file: warnings, or the error if it can't be decoded.
	private func messages(_ json: String) throws -> [String] {
		let diagnostics = Diagnostics(path: "/Texts.xcstrings", data: Data(json.utf8))
		do {
			return try diagnostics.messages(for: JSONDecoder().decode(Catalog.self, from: diagnostics.data))
		} catch let error as DecodingError {
			return [diagnostics.message(for: error)]
		}
	}

	// MARK: Warnings

	@Test("Warnings point to the language, or to the key if the language is missing")
	func warnings() throws {
		#expect(try messages("""
			{
			  "sourceLanguage" : "en",
			  "strings" : {
			    "booking" : {
			      "localizations" : {
			        "de" : { "stringUnit" : { "value" : "%lld" } },
			        "en" : { "stringUnit" : { "value" : "%@" } }
			      }
			    },
			    "login" : {
			      "localizations" : {
			        "en" : { "stringUnit" : { "value" : "Login" } }
			      }
			    }
			  }
			}
			""") == [
			"/Texts.xcstrings:6: warning: 'booking' (de): Argument 1 is an integer, but a string in en",
			"/Texts.xcstrings:10: warning: 'login' (de): The translation is missing",
		])
	}

	@Test("Swapped names are errors, next to the warnings")
	func swappedNames() throws {
		#expect(try messages("""
			{
			  "sourceLanguage" : "en",
			  "strings" : {
			    "login" : {
			      "localizations" : {
			        "de" : { "stringUnit" : { "value" : "" } },
			        "en" : { "stringUnit" : { "value" : "Login" } }
			      }
			    },
			    "summary" : {
			      "localizations" : {
			        "de" : { "stringUnit" : { "value" : "%(room)@: gebucht von %(guest)@" } },
			        "en" : { "stringUnit" : { "value" : "%(guest)@ booked %(room)@" } }
			      }
			    }
			  }
			}
			""") == [
			"/Texts.xcstrings:12: error: 'summary' (de): Argument 1 is called 'room', but 'room' is argument 2 in en",
			"/Texts.xcstrings:12: error: 'summary' (de): Argument 2 is called 'guest', but 'guest' is argument 1 in en",
			"/Texts.xcstrings:6: warning: 'login' (de): The translation is empty",
		])
	}

	@Test("Catalogs without mistakes have no warnings")
	func valid() throws {
		#expect(try messages(#"{ "sourceLanguage" : "en", "strings" : {} }"#).isEmpty)
	}

	// MARK: Errors

	@Test("Errors point to the text that can't be decoded")
	func malformedText() throws {
		#expect(try messages("""
			{
			  "sourceLanguage" : "en",
			  "strings" : {
			    "rooms" : {
			      "localizations" : {
			        "en" : { "stringUnit" : { "value" : "%d rooms" } }
			      }
			    }
			  }
			}
			""") == ["/Texts.xcstrings:6: error: 'rooms' (en): Malformed placeholder at offset 0 in template '%d rooms'"])
	}

	@Test("Errors outside of a key have no line")
	func invalidFile() throws {
		let messages = try messages("<<<<<<< HEAD")

		#expect(messages.count == 1)
		#expect(messages.first?.hasPrefix("/Texts.xcstrings: error: ") == true)
	}
}

struct LinesTests {

	@Test("Only keys and languages count, not the same text elsewhere")
	func sameText() {
		let lines = Lines(of: Data("""
			{
			  "de" : "strings",
			  "strings" : {
			    "de" : { "comment" : "{ \\"en\\" : [",
			      "tags" : ["en", { "de" : 1 }],
			      "localizations" : {
			        "en" : { "stringUnit" : { "en" : "de" } },
			        "de" : {}
			      }
			    },
			    "en" : {}
			  }
			}
			""".utf8))

		#expect(lines.line(key: "de", language: "en") == 7)
		#expect(lines.line(key: "de", language: "de") == 8)
		#expect(lines.line(key: "de", language: "fr") == 4)
		#expect(lines.line(key: "en", language: "en") == 11)
		#expect(lines.line(key: "fr", language: nil) == 1)
	}

	@Test("Escaped keys are found", arguments: [
		(#"say \"hi\""#, "say \"hi\""),
		(#"back\\"#, "back\\"),
		(#"a\nb"#, "a\nb"),
		(#"\u00fc"#, "ü"),
	])
	func escaped(text: String, key: String) {
		let lines = Lines(of: Data("{ \"strings\" : {\n\"\(text)\" : {} } }".utf8))

		#expect(lines.line(key: key, language: nil) == 2)
	}

	@Test("Files that aren't JSON don't crash", arguments: [":", "}}:", "{\"a", "]", ""])
	func invalid(text: String) {
		#expect(Lines(of: Data(text.utf8)).line(key: "a", language: nil) == 1)
	}
}
