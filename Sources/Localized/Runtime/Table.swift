//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import Synchronization

/// One string catalog, loaded from a bundle.
public struct Table: Sendable {

	/// The decoded catalog.
	let catalog: Catalog

	/// The catalog's file name.
	let name: String

	/// The catalog's languages by maximal identifier: "es-Latn-419" → "es-419", "zh-Hant-TW" → "zh-Hant".
	///
	/// Comparing maximal identifiers matches a locale to a catalog language regardless of how either
	/// is written: "de" and "de-Latn-DE" are the same language.
	let languages: [String: String]

	/// The result of `preferredLanguages(for:)` per locale identifier.
	private let cache = Cache()

	public init(name: String, bundle: Bundle) {
		guard let url = bundle.url(forResource: name, withExtension: "xcstrings") else {
			fatalError("String catalog '\(name).xcstrings' not found in \(bundle.bundlePath)")
		}

		do {
			let decoder = JSONDecoder()
			let data = try Data(contentsOf: url)

			self.catalog = try decoder.decode(Catalog.self, from: data)
		} catch {
			fatalError("String catalog '\(name).xcstrings' couldn't be loaded: \(error)")
		}

		self.languages = Self.languages(of: catalog)
		self.name = name
	}

	/// The localized string for `key`.
	///
	/// - Parameters:
	///   - key: A key of the catalog.
	///   - arguments: The values for the placeholders, in argument order.
	///   - locale: The locale to localize for. Defaults to `Locale.scoped`.
	public func localize(_ key: String, arguments: [Argument] = [], locale: Locale = .scoped) -> String {
		guard let entry = catalog.strings[key] else {
			assertionFailure("Key '\(key)' isn't in table '\(name)'")
			return key
		}

		if let localizations = entry.localizations {
			for language in preferredLanguages(for: locale) {
				if let localization = localizations[language], localization.isUsable {
					return render(localization, locale: locale, arguments: arguments)
				}
			}

			// 2. The source language, formatted with its own locale.
			if let localization = localizations[catalog.sourceLanguage], localization.isUsable {
				return render(localization, locale: Locale(identifier: catalog.sourceLanguage), arguments: arguments)
			}
		}

		assert(arguments.isEmpty, "Key '\(key)' in table '\(name)' takes arguments but has no source localization")
		return key
	}
}

// MARK: -

extension Table {

	/// The catalog languages that suit `locale`, best first: the locale itself, then its CLDR parent
	/// locales up to the root.
	///
	/// `es-MX` → es-419, es · `pt-AO` → pt-PT, pt · `en-AU` → en-GB, en · `zh-HK` → zh-Hant · `de-AT` → de.
	/// A parent chain never leaves its language, so other languages are never returned.
	///
	/// `Bundle.preferredLocalizations(from:forPreferences:)` would do this on Apple platforms, but on
	/// Linux it returns the first available localization regardless of the preference.
	private func preferredLanguages(for locale: Locale) -> [String] {
		let identifier = locale.identifier

		if let preferred = cache[identifier] {
			return preferred
		}

		let preferred = resolvePreferredLanguages(for: locale)
		cache[identifier] = preferred
		return preferred
	}

	/// Walks the locale's parent chain. Several ICU calls per step, so `preferredLanguages(for:)`
	/// caches the result.
	private func resolvePreferredLanguages(for locale: Locale) -> [String] {
		var preferred: [String] = []
		var current: Locale.Language? = locale.language
		var steps = 0

		// The parent of the root is the root again, so the chain is cut there, and after a few steps
		// in case a parent ever repeats itself.
		while let language = current, language.languageCode?.identifier != "root", steps < 8 {
			if let key = languages[language.maximalIdentifier], !preferred.contains(key) {
				preferred.append(key)
			}

			current = language.parent
			steps += 1
		}

		return preferred
	}

	/// The catalog's languages by maximal identifier.
	///
	/// Where two keys share a maximal identifier ("pt" and "pt-BR"), the one written minimally wins.
	private static func languages(of catalog: Catalog) -> [String: String] {
		let keys = Set(catalog.strings.values.flatMap { $0.localizations?.keys ?? [:].keys })
		var languages: [String: String] = [:]

		for key in keys.sorted() {
			let language = Locale.Language(identifier: key)
			let maximal = language.maximalIdentifier

			if languages[maximal] == nil || key == language.minimalIdentifier {
				languages[maximal] = key
			}
		}

		return languages
	}

	private func render(_ localization: Catalog.Localization, locale: Locale, arguments: [Argument]) -> String {
		let rule = Plural.Rule.rule(for: locale.language)

		switch localization {
			case .plain(let template):
				return render(template, substitutions: [:], rule: rule, locale: locale, arguments: arguments)

			case .plural(let templates):
				let count = count(in: templates, arguments: arguments)
				let template = variant(of: templates, for: count, rule: rule)
				return render(template, substitutions: [:], rule: rule, locale: locale, arguments: arguments)

			case .substituted(let template, let substitutions):
				return render(template, substitutions: substitutions, rule: rule, locale: locale, arguments: arguments)
		}
	}

	/// - Parameter argument: The substituted integer for `%arg`, inside a substitution's variant.
	private func render(
		_ template: Template,
		substitutions: [String: Catalog.Substitution],
		rule: Plural.Rule?,
		locale: Locale,
		arguments: [Argument],
		argument: Int? = nil
	) -> String {
		var output = ""
		var next = 0

		for segment in template.segments {
			switch segment {
				case .literal(let text):
					output += text

				case .string(let position, _):
					output += string(at: index(for: position, next: &next), in: arguments)

				case .integer(let position, _):
					output += integer(at: index(for: position, next: &next), in: arguments).formatted(.number.locale(locale))

				case .substitution(let name, let position):
					// A substitution occupies an argument position like any placeholder.
					_ = index(for: position, next: &next)

					guard let substitution = substitutions[name] else {
						assertionFailure("Template references undefined substitution '\(name)'")
						continue
					}

					let count = integer(at: substitution.argNum - 1, in: arguments)
					let variant = variant(of: substitution.templates, for: count, rule: rule)
					output += render(variant, substitutions: [:], rule: rule, locale: locale, arguments: arguments, argument: count)

				case .argument:
					guard let argument else {
						assertionFailure("%arg outside a substitution")
						continue
					}
					output += argument.formatted(.number.locale(locale))
			}
		}

		return output
	}
}

// MARK: - Plurals

extension Table {

	/// An explicit `zero` first, then the CLDR category, then `other`, as Foundation does.
	private func variant(of templates: [Plural: Template], for count: Int, rule: Plural.Rule?) -> Template {
		if count == 0, let zero = templates[.zero] {
			return zero
		}

		let category = rule?.category(for: count) ?? .other

		// The decoder guarantees `other`.
		return templates[category] ?? templates[.other]!
	}

	/// The integer that selects the variant: the first `%lld` in `other`.
	private func count(in templates: [Plural: Template], arguments: [Argument]) -> Int {
		guard let other = templates[.other] else {
			return 0
		}

		var next = 0
		for segment in other.segments {
			switch segment {
				case .integer(let position, _):
					return integer(at: index(for: position, next: &next), in: arguments)
				case .string(let position, _), .substitution(_, let position):
					_ = index(for: position, next: &next)
				case .literal, .argument:
					break
			}
		}

		assertionFailure("Plural without %lld in its 'other' variant")
		return 0
	}
}

// MARK: - Arguments

extension Table {

	/// The 0-based argument index of a placeholder: its position, or the next sequential index.
	private func index(for position: Int?, next: inout Int) -> Int {
		if let position {
			return position - 1
		}
		defer { next += 1 }
		return next
	}

	private func string(at index: Int, in arguments: [Argument]) -> String {
		guard arguments.indices.contains(index), case .string(let value) = arguments[index] else {
			assertionFailure("Expected a String argument at index \(index), got \(arguments)")
			return ""
		}
		return value
	}

	private func integer(at index: Int, in arguments: [Argument]) -> Int {
		guard arguments.indices.contains(index), case .integer(let value) = arguments[index] else {
			assertionFailure("Expected an Int argument at index \(index), got \(arguments)")
			return 0
		}
		return value
	}
}

// MARK: -

extension Catalog.Localization {

	/// Whether the localization has text. Xcode writes an empty value for a language
	/// that was added but not translated yet.
	var isUsable: Bool {
		switch self {
			case .plain(let template), .substituted(let template, _):
				!template.segments.isEmpty
			case .plural(let templates):
				templates[.other].map { !$0.segments.isEmpty } ?? false
		}
	}
}

// MARK: - Cache

extension Table {

	/// Preferred catalog languages per locale identifier, shared by every copy of a table.
	///
	/// A class, because `Mutex` can't be copied and `Table` is a copyable struct. Lookups are computed
	/// outside the lock, so two tasks may compute the same entry once each, but never block each other
	/// on ICU calls.
	private final class Cache: Sendable {

		/// Entries beyond this aren't stored, so arbitrary locales can't grow the cache without bound.
		/// Real traffic produces a handful: supported languages times the regions visitors come from.
		private static let limit = 256

		private let storage = Mutex<[String: [String]]>([:])

		subscript(identifier: String) -> [String]? {
			get {
				storage.withLock { $0[identifier] }
			}
			set {
				storage.withLock { entries in
					guard entries.count < Self.limit || entries[identifier] != nil else {
						return
					}
					entries[identifier] = newValue
				}
			}
		}
	}
}
