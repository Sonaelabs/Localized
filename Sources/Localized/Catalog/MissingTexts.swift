//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation

extension Catalog {

	/// All missing and empty texts, sorted by key and language. Part of `problems`: tables use the
	/// next language instead.
	///
	/// - A key without text in the source language is reported once, whatever other languages have.
	/// - A translation isn't missing if a parent has it: `en-GB` uses the text of en.
	/// - The translations of keys marked "Don't translate" are never reported, only their source text.
	package var missingTexts: [Issue] {
		let languages = Languages(of: self)
		let names = Set(languages.names.values).union([sourceLanguage]).sorted().map { name in
			(name, languages.resolve(Locale.Language(identifier: name)))
		}

		return strings.sorted { $0.key < $1.key }.flatMap { key, entry -> [Issue] in
			let localizations = entry.localizations ?? [:]
			func hasText(_ language: String) -> Bool {
				localizations[language]?.isEmpty == false
			}

			guard hasText(sourceLanguage) else {
				let problem = localizations[sourceLanguage] == nil ? "missing" : "empty"
				return [Issue(key: key, language: sourceLanguage, severity: .warning, reason: "The source text is \(problem)")]
			}

			guard entry.shouldTranslate != false else {
				return []
			}

			return names.flatMap { language, fallbacks -> [Issue] in
				if let localization = localizations[language], !localization.isEmpty {
					let plural = Plural(language: Locale.Language(identifier: language))
					return localization.missingVariants(plural: plural).map { Issue(key: key, language: language, severity: .warning, reason: $0) }
				}

				if fallbacks.contains(where: hasText) {
					return []
				}

				let problem = localizations[language] == nil ? "missing" : "empty"
				return [Issue(key: key, language: language, severity: .warning, reason: "The translation is \(problem)")]
			}
		}
	}
}

// MARK: - Plurals

private extension Catalog.Localization {

	/// Describes the plural variants without text.
	///
	/// - Parameter plural: The plural rules of the localization's language.
	func missingVariants(plural: Plural?) -> [String] {
		switch self {
			case .plain:
				[]
			case .plural(let templates):
				Self.missingVariants(in: templates, plural: plural).map { "The plural variant \($0)" }
			case .substituted(_, let substitutions):
				substitutions.sorted { $0.key < $1.key }.flatMap { name, substitution in
					Self.missingVariants(in: substitution.templates, plural: plural).map { "The substitution '\(name)': the plural variant \($0)" }
				}
		}
	}

	private static func missingVariants(in templates: [Plural.Category: Template], plural: Plural?) -> [String] {
		let needed = plural?.rules.map(\.category) ?? []

		return Plural.Category.allCases.compactMap { category in
			if let template = templates[category] {
				template.segments.isEmpty ? "'\(category.rawValue)' is empty" : nil
			} else {
				needed.contains(category) ? "'\(category.rawValue)' is missing" : nil
			}
		}
	}
}
