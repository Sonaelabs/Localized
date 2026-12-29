//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

/// CLDR's cardinal plural rules from `Resources/plurals.json`, as test data.
///
/// Only the `@integer` samples are read: Localized selects plurals for integers only.
enum CLDR {

	/// One locale of `plurals.json` with its integer samples per category.
	struct Locale: Sendable, CustomTestStringConvertible {

		/// The CLDR identifier, e.g. "pt-PT".
		let identifier: String

		/// The integers CLDR lists for each category, e.g. `.few: [2, 3, 4, 22, …]`.
		let samples: [Plural.Category: [Int]]

		var testDescription: String { identifier }
	}

	/// The CLDR version of `plurals.json`.
	static let version: String = file.supplemental.version.cldr

	/// Every locale of `plurals.json`, sorted by identifier.
	static let locales: [Locale] = file.supplemental.cardinal
		.map { identifier, rules in
			Locale(identifier: identifier, samples: samples(from: rules))
		}
		.sorted { $0.identifier < $1.identifier }

	/// The CLDR locale whose rule applies to `language`: its region's or script's own entry
	/// (`pt-PT`, `kok-Latn`), else its language's (`de` for `de-AT`), else `nil`.
	static func locale(for language: Foundation.Locale.Language) -> Locale? {
		guard let code = language.languageCode?.identifier else {
			return nil
		}
		if let region = language.region?.identifier, let locale = byIdentifier["\(code)-\(region)"] {
			return locale
		}
		if let script = language.script?.identifier, let locale = byIdentifier["\(code)-\(script)"] {
			return locale
		}
		return byIdentifier[code]
	}

	private static let byIdentifier = Dictionary(uniqueKeysWithValues: locales.map { ($0.identifier, $0) })

	// MARK: File

	private struct File: Decodable {
		let supplemental: Supplemental

		struct Supplemental: Decodable {
			let version: Version
			let cardinal: [String: [String: String]]

			enum CodingKeys: String, CodingKey {
				case version
				case cardinal = "plurals-type-cardinal"
			}
		}

		struct Version: Decodable {
			let cldr: String

			enum CodingKeys: String, CodingKey {
				case cldr = "_cldrVersion"
			}
		}
	}

	private static let file: File = {
		guard let url = Bundle.module.url(forResource: "plurals", withExtension: "json", subdirectory: "Resources") else {
			fatalError("Missing fixture: Resources/plurals.json")
		}
		do {
			return try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
		} catch {
			fatalError("Resources/plurals.json couldn't be decoded: \(error)")
		}
	}()

	// MARK: Samples

	/// `["pluralRule-count-one": "i = 1 and v = 0 @integer 1", …]` → `[.one: [1], …]`
	private static func samples(from rules: [String: String]) -> [Plural.Category: [Int]] {
		var samples: [Plural.Category: [Int]] = [:]

		for (key, rule) in rules {
			guard let category = Plural.Category(rawValue: String(key.dropFirst("pluralRule-count-".count))) else {
				fatalError("Unknown plural category in '\(key)'")
			}
			let integers = integers(in: rule)
			if !integers.isEmpty {
				samples[category] = integers
			}
		}

		return samples
	}

	/// The integers after `@integer`, up to `@decimal`.
	///
	/// `"… @integer 0, 2~4, 100, 1c3, … @decimal 0.0~1.5"` → `[0, 2, 3, 4, 100]`.
	/// Skips `…` and compact notation (`1c3`, `1e6`), which aren't plain integers.
	private static func integers(in rule: String) -> [Int] {
		guard let start = rule.range(of: "@integer") else {
			return []
		}
		let end = rule.range(of: "@decimal", range: start.upperBound..<rule.endIndex)?.lowerBound ?? rule.endIndex

		return rule[start.upperBound..<end]
			.split(separator: ",")
			.map { $0.trimmingCharacters(in: .whitespaces) }
			.filter { !$0.isEmpty && $0 != "…" && !$0.contains("c") && !$0.contains("e") }
			.flatMap { token -> [Int] in
				let bounds = token.split(separator: "~").compactMap { Int($0) }
				switch bounds.count {
					case 1: return [bounds[0]]
					case 2: return Array(bounds[0]...bounds[1])
					default: fatalError("Unexpected sample '\(token)' in '\(rule)'")
				}
			}
	}
}
