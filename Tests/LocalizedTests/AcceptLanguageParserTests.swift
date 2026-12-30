//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

struct AcceptLanguageParserTests {

	private func locales(_ header: String, supported: [String] = ["en", "de"]) -> [String] {
		let parser = AcceptLanguageParser(supported: supported.map(Locale.Language.init(identifier:)))
		return parser.locales(from: header).map { $0.identifier(.bcp47) }
	}

	// MARK: Matching

	@Test("Supported languages are found, with the region from the header", arguments: [
		(["en", "de", "ja"], "fr-FR, de-AT;q=0.8, en;q=0.5", ["de-AT", "en"]),
		(["en", "de"], "de-AT", ["de-AT"]),
		(["en", "de"], "fr-FR, de;q=0.8", ["de"]),
		(["en", "de"], "fr, *", []),
		(["en"], "en-GB", ["en-GB"]),
		(["pt-PT"], "pt-BR", []),
		(["pt-PT"], "pt-AO", ["pt-AO"]),
		// Without a region in the header, the supported language stays as it is.
		(["pt-BR"], "pt", ["pt-BR"]),
		(["en", "de"], "DE-at", ["de-AT"]),
		// Only the region is used, not the calendar.
		(["en", "de"], "de-AT-u-ca-buddhist", ["de-AT"]),
	])
	func matching(supported: [String], header: String, expected: [String]) {
		#expect(locales(header, supported: supported) == expected)
	}

	/// A script that the region implies is left out, so this compares whole languages.
	@Test("The script of the supported language is kept", arguments: [
		("zh-Hant", "zh-TW", "zh-Hant-TW"),
		("zh-CN", "zh-Hans-HK", "zh-Hans-HK"),
		("sr-Latn", "sr-Latn-RS", "sr-Latn-RS"),
	])
	func script(supported: String, header: String, expected: String) {
		let parser = AcceptLanguageParser(supported: ["en", supported].map(Locale.Language.init(identifier:)))

		#expect(parser.locales(from: header).map(\.language.maximalIdentifier) == [expected])
	}

	@Test("A table picks the same language for the result as for the reader's locale")
	func tables() throws {
		let table = Fixture.table("Regions")
		let supported = table.catalogLanguages.names.values.sorted()
		let parser = AcceptLanguageParser(supported: supported.map(Locale.Language.init(identifier:)))

		let mismatches = Locale.availableIdentifiers.filter { identifier in
			let locale = Locale(identifier: identifier)
			let result = parser.locales(from: identifier.replacing("_", with: "-")).first

			let expected = table.catalogLanguages.resolve(locale.language).first
			return result.flatMap { table.catalogLanguages.resolve($0.language).first } != expected
		}

		#expect(mismatches.isEmpty, "\(mismatches.count): \(mismatches.prefix(20))")
	}

	// MARK: Order

	@Test("The highest weight is first, and each supported language appears once", arguments: [
		("en;q=0.5, de", ["de", "en"]),
		("en, de", ["en", "de"]),
		("de;q=0.5, en;q=0.5", ["de", "en"]),
		("de-AT, de-DE, en", ["de-AT", "en"]),
		("de-AT;q=0.5, en;q=0.7, de-CH;q=0.9", ["de-CH", "en"]),
	])
	func order(header: String, expected: [String]) {
		#expect(locales(header) == expected)
	}

	// MARK: Syntax

	@Test("Spaces and uppercase weights are allowed", arguments: [
		"en ; q = 0.5 , de-AT ; q = 0.8",
		" en;q=0.5\t,\tde-AT ",
		"en;Q=0.5,de-AT;Q=0.8",
	])
	func spelling(header: String) {
		#expect(locales(header) == ["de-AT", "en"])
	}

	@Test("Headers without entries have no result", arguments: ["", " ", ",", ", ,"])
	func empty(header: String) {
		#expect(locales(header).isEmpty)
	}

	@Test("Ignored entries don't discard the others", arguments: [
		"de;q=0", "de;q=0.000", "*", "*;q=0.5",
		"de;q=2", "de;q=1.001", "de;q=-1", "de;q=abc", "de;q=nan", "de;q=0.5.5", "de;q=", "de;", "de;x=1",
		"", "de_AT", "de-", "-de", "de--AT", "de AT", "de-abcdefghi", "de-Ö", "dé", "de-*",
	])
	func ignored(entry: String) {
		#expect(locales("\(entry), en;q=0.1") == ["en"])
		#expect(locales("en;q=0.1, \(entry)") == ["en"])
	}

	// MARK: Limits

	@Test("Only the first 16 entries are read")
	func entries() {
		let others = Array(repeating: "fr", count: 15)

		#expect(locales((others + ["de", "en"]).joined(separator: ",")) == ["de"])
	}

	@Test("Only the first 1,024 bytes are read, without an entry that goes on after them")
	func bytes() {
		func header(_ last: String, endingAt count: Int) -> String {
			let start = "en,"
			return start + String(repeating: " ", count: count - start.utf8.count - last.utf8.count) + last
		}

		#expect(locales(header("de", endingAt: 1024)) == ["en", "de"])
		#expect(locales(header("de", endingAt: 1024) + ",ja", supported: ["en", "de", "ja"]) == ["en", "de"])
		// Cut after 1,024 bytes, these would be "de" and "de;q=0".
		#expect(locales(header("de-AT", endingAt: 1027)) == ["en"])
		#expect(locales(header("de;q=0.5", endingAt: 1026)) == ["en"])
	}
}
