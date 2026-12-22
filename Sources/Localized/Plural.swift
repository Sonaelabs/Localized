//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// A CLDR plural category.
package enum Plural: String, CaseIterable, Decodable, CodingKeyRepresentable, Sendable {

	case zero
	case one
	case two
	case few
	case many
	case other

	/// Selects the plural category for an integer.
	struct Rule: Sendable {

		private let select: @Sendable (Int) -> Plural

		private init(_ select: @escaping @Sendable (Int) -> Plural) {
			self.select = select
		}

		init(for language: Locale.Language) {
			self = Self.exceptions[language] ?? language.languageCode.flatMap { Self.rules[$0] } ?? .onlyOther
		}

		/// CLDR rules use the absolute value: -1 selects like 1.
		func category(for count: Int) -> Plural {
			let magnitude = Int(clamping: count.magnitude)
			return select(magnitude)
		}
	}
}

// MARK: -

extension Plural.Rule {

	private static let onlyOther = Self {
		_ in .other
	}

	private static let oneOther = Self {
		$0 == 1 ? .one : .other
	}
}

// MARK: -

extension Plural.Rule {

	private static let exceptions: [Locale.Language: Plural.Rule] = [
		.init(identifier: "pt-PT"): .oneOther,
	]

	private static let rules: [Locale.LanguageCode: Plural.Rule] = [
		"de": .oneOther,
		"en": .oneOther,
		"ja": .onlyOther,
	]
}
