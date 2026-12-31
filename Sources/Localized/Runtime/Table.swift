//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation

/// One string catalog, loaded from a bundle.
public struct Table: Sendable {

	/// The catalog's file name.
	let name: String

	/// The language used if the catalog has none for the reader.
	private let sourceLanguage: String

	/// The translations of each key by language, without empty ones.
	private let strings: [String: Catalog.Entry.Localizations]

	let catalogLanguages: Catalog.Languages

	/// The names of the catalog's languages for each reader's language in `readers`, best first.
	let languages: [Locale.Language: [String]]

	/// The plural rules of each catalog language.
	let plurals: [String: Plural]

	/// Loads a catalog that `Package.swift` declares with `.copy`. With `.process` or no rule, the build
	/// compiles it on macOS, and the bundle doesn't have the original.
	public init(name: String, bundle: Bundle) {
		let catalog = Self.catalog(name: name, bundle: bundle)
		self.init(name: name, catalog: catalog)
	}

	/// Stops the process if the catalog is missing or can't be read.
	private static func catalog(name: String, bundle: Bundle) -> Catalog {
		guard let url = bundle.url(forResource: name, withExtension: "xcstrings") else {
			fatalError("String catalog '\(name).xcstrings' not found in \(bundle.bundlePath). Declare it with .copy in Package.swift.")
		}

		do {
			let decoder = JSONDecoder()
			let data = try Data(contentsOf: url)

			return try decoder.decode(Catalog.self, from: data)
		} catch {
			fatalError("String catalog '\(name).xcstrings' couldn't be loaded: \(error)")
		}
	}

	init(name: String, catalog: Catalog) {
		self.name = name
		self.sourceLanguage = catalog.sourceLanguage
		self.strings = catalog.strings.mapValues { entry in
			(entry.localizations ?? [:]).filter { !$0.value.isEmpty }
		}

		let catalogLanguages = Catalog.Languages(of: catalog)
		self.catalogLanguages = catalogLanguages
		self.languages = Self.readers.mapValues { catalogLanguages.names(for: $0) }

		self.plurals = catalog.languages.reduce(into: [:]) { plurals, key in
			plurals[key] = Plural(language: Locale.Language(identifier: key))
		}
	}

	/// The localized string for `key`.
	///
	/// Uses the first language that has text, from the reader's own up through its parents:
	/// `es-MX` → es-419 → es. After the last parent, it uses the catalog's source language.
	///
	/// - Parameters:
	///   - key: A key of the catalog.
	///   - arguments: The values for the placeholders, in argument order.
	///   - locale: The locale to localize for. Defaults to `Locale.scoped`.
	public func localize(_ key: String, arguments: [Argument] = [], locale: Locale = .scoped) -> String {
		guard let localizations = strings[key] else {
			assertionFailure("Key '\(key)' isn't in table '\(name)'")
			return key
		}

		for language in languages(for: locale.language) {
			if let localization = localizations[language] {
				return render(localization, language: language, locale: locale, arguments: arguments)
			}
		}

		// The source language, formatted with its own locale.
		if let localization = localizations[sourceLanguage] {
			return render(localization, language: sourceLanguage, locale: Locale(identifier: sourceLanguage), arguments: arguments)
		}

		// Not translated into the source language either. Reporting that is up to the code generator.
		return key
	}
}

// MARK: - Problems

extension Table {

	/// Everything the build reports in a catalog that it can read, in the same order: mistakes, then missing texts.
	/// For tests, so that an incomplete catalog can fail them. Empty if the catalog has no problems.
	///
	/// A translation is expected in every language that the catalog contains. A language that no key
	/// has isn't a problem.
	///
	/// Like `init(name:bundle:)`, it stops if the catalog is missing or can't be read.
	///
	/// - Returns: One text per problem, such as `'greeting' (de): The translation is empty`.
	public static func problems(in name: String, bundle: Bundle) -> [String] {
		let catalog = catalog(name: name, bundle: bundle)
		return catalog.problems.map(\.description)
	}
}

// MARK: - Languages

extension Table {

	/// The names of the catalog's languages for a reader's language, best first.
	private func languages(for reader: Locale.Language) -> [String] {
		// Foundation doesn't list unusual combinations, such as "ja-DE". Resolving takes much longer.
		languages[reader] ?? catalogLanguages.resolve(reader)
	}

	/// The languages of all locales that Foundation knows, with their parents. Shared by all tables.
	private static let readers: [Locale.Language: [Locale.Language]] = {
		Locale.availableIdentifiers.sorted().reduce(into: [:]) { readers, identifier in
			let language = Locale(identifier: identifier).language
			let parents = Array(Catalog.Languages.parents(from: language))
			readers[language] = parents

			// The same language with its script and region, which some clients send: "zh-Hans-CN".
			// Foundation skips parents for some of them: "es-Latn-MX" → es.
			if let first = parents.first, readers[first] == nil {
				readers[first] = parents
			}

			// The same language without its script, if that's the default one: "zh-CN".
			// On Linux, Foundation only lists "zh-Hans-CN".
			let short = Locale.Language(languageCode: language.languageCode, region: language.region)
			if readers[short] == nil, Catalog.Languages.maximal(short) == parents.first {
				readers[short] = Array(Catalog.Languages.parents(from: short))
			}
		}
	}()
}

// MARK: - Rendering

extension Table {

	/// - Parameters:
	///   - language: The catalog language of `localization`. Its rules select plurals: `pt-AO` reads
	///     pt-PT text, whose variants were written for pt-PT's rules.
	///   - locale: Formats the integers.
	private func render(_ localization: Catalog.Localization, language: String, locale: Locale, arguments: [Argument]) -> String {
		let plural = plurals[language]

		switch localization {
			case .plain(let template):
				return render(template, substitutions: [:], plural: plural, locale: locale, arguments: arguments)

			case .plural(let templates):
				let count = count(in: templates, arguments: arguments)
				let template = variant(of: templates, for: count, plural: plural)
				return render(template, substitutions: [:], plural: plural, locale: locale, arguments: arguments)

			case .substituted(let template, let substitutions):
				return render(template, substitutions: substitutions, plural: plural, locale: locale, arguments: arguments)
		}
	}

	/// - Parameter argument: The substituted integer for `%arg`, inside a substitution's variant.
	private func render(
		_ template: Template,
		substitutions: [String: Catalog.Substitution],
		plural: Plural?,
		locale: Locale,
		arguments: [Argument],
		argument: Int? = nil
	) -> String {
		var output = ""

		for segment in template.segments {
			switch segment {
				case .literal(let text):
					output += text

				case .string(let index, _):
					output += string(at: index, in: arguments)

				case .integer(let index, _):
					output += integer(at: index, in: arguments).formatted(.number.locale(locale))

				case .substitution(let name):
					guard let substitution = substitutions[name] else {
						assertionFailure("Template references undefined substitution '\(name)'")
						continue
					}

					let count = integer(at: substitution.argNum - 1, in: arguments)
					let variant = variant(of: substitution.templates, for: count, plural: plural)
					output += render(variant, substitutions: [:], plural: plural, locale: locale, arguments: arguments, argument: count)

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

	/// An explicit `zero` first, then the CLDR category, then `other`.
	private func variant(of templates: [Plural.Category: Template], for count: Int, plural: Plural?) -> Template {
		if count == 0, let zero = templates[.zero] {
			return zero
		}

		let category = plural?.category(for: count) ?? .other

		// The decoder guarantees `other`.
		return templates[category] ?? templates[.other]!
	}

	/// The integer that selects the variant: the first `%lld` in `other`.
	private func count(in templates: [Plural.Category: Template], arguments: [Argument]) -> Int {
		for case .integer(let index, _) in templates[.other]?.segments ?? [] {
			return integer(at: index, in: arguments)
		}

		assertionFailure("Plural without %lld in its 'other' variant")
		return 0
	}
}

// MARK: - Arguments

extension Table {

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
