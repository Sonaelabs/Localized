//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation

/// Finds the languages an app supports in an `Accept-Language` header.
public struct AcceptLanguageParser: Sendable {

	/// The header comes from outside, so only its beginning is read.
	private static let maximumBytes = 1024
	private static let maximumEntries = 16

	/// The supported languages as the app spells them, by language with its script and region.
	private let supported: [Locale.Language: Locale.Language]

	/// - Parameter supported: The languages of the app. If two are the same, such as `pt` and `pt-BR`,
	///   the first one wins.
	public init(supported: [Locale.Language]) {
		self.supported = Dictionary(supported.map { (Catalog.Languages.maximal($0), $0) }) { first, _ in first }
	}

	/// The supported languages that the reader prefers, best first, with the regions from the header:
	/// `de-AT` if the app supports `de`.
	///
	/// Languages match like in a `Table`. The result is empty if none does, so the default is up to
	/// the caller. Invalid entries are ignored.
	///
	/// - Parameter header: The value of the header, such as `de-AT, en;q=0.5`.
	public func locales(from header: String) -> [Locale] {
		var found: Set<Locale.Language> = []

		// Sorting is stable: equal weights keep their order.
		return entries(of: header).sorted { $0.weight > $1.weight }.compactMap { entry in
			// Like the locale that a table gets. On Apple platforms, "no" becomes "nb".
			let reader = Locale(identifier: entry.tag).language

			guard
				let match = Catalog.Languages.parents(from: reader).first(where: { supported[$0] != nil }),
				let language = supported[match],
				found.insert(match).inserted
			else {
				return nil
			}

			return Self.locale(for: language, region: reader.region ?? language.region)
		}
	}

	/// `language` in `region`, with its script only if the region doesn't imply it: `zh-Hans-HK`, but `de-AT`.
	/// On Linux, Foundation always writes the script, and skips parents then: "es-Latn-MX" → es.
	private static func locale(for language: Locale.Language, region: Locale.Region?) -> Locale {
		var components = Locale.Language.Components(languageCode: language.languageCode, region: region)

		if Locale.Language(components: components).script != language.script {
			components.script = language.script
		}

		return Locale(languageComponents: components)
	}

	/// The valid entries in the order of the header.
	private func entries(of header: String) -> [(tag: String, weight: Double)] {
		// One byte more than allowed, to see whether the last entry is complete: "en-GB" could be cut to "en".
		let bytes = header.utf8.prefix(Self.maximumBytes + 1)
		var entries = bytes.split(separator: UInt8(ascii: ","), omittingEmptySubsequences: false)

		if bytes.count > Self.maximumBytes {
			entries.removeLast()
		}

		return entries.prefix(Self.maximumEntries).compactMap { entry in
			let pattern = /[ \t]*([A-Za-z0-9]{1,8}(?:-[A-Za-z0-9]{1,8})*)[ \t]*(?:;[ \t]*[Qq][ \t]*=[ \t]*([0-9.]+)[ \t]*)?/

			guard let match = String(decoding: entry, as: UTF8.self).wholeMatch(of: pattern) else {
				return nil
			}

			// Without a weight, it's 1.
			guard let weight = Double(match.2 ?? "1"), weight > 0, weight <= 1 else {
				return nil
			}

			return (String(match.1), weight)
		}
	}
}
