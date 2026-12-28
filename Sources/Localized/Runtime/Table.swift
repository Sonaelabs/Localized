//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation

/// One string catalog, loaded from a bundle.
public struct Table: Sendable {

	/// The decoded catalog.
	let catalog: Catalog

	/// The catalog's file name.
	let name: String

	/// The names of the languages in the catalog, by language with its script and region.
	let languages: [Locale.Language: String]

	/// The plural rule of each catalog language.
	let rules: [String: Plural.Rule]

	public init(name: String, bundle: Bundle) {
		guard let url = bundle.url(forResource: name, withExtension: "xcstrings") else {
			fatalError("String catalog '\(name).xcstrings' not found in \(bundle.bundlePath)")
		}

		do {
			let decoder = JSONDecoder()
			let data = try Data(contentsOf: url)

			self.init(name: name, catalog: try decoder.decode(Catalog.self, from: data))
		} catch {
			fatalError("String catalog '\(name).xcstrings' couldn't be loaded: \(error)")
		}
	}

	init(name: String, catalog: Catalog) {
		self.catalog = catalog
		self.name = name
		self.languages = Self.languages(of: catalog)
		self.rules = catalog.languages.reduce(into: [:]) { rules, key in
			rules[key] = Plural.Rule.rule(for: Locale.Language(identifier: key))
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
		guard let entry = catalog.strings[key] else {
			assertionFailure("Key '\(key)' isn't in table '\(name)'")
			return key
		}

		if let localizations = entry.localizations {
			for language in Self.parents(from: locale.language) {
				if let name = languages[language], let localization = localizations[name], localization.isUsable {
					return render(localization, language: name, locale: locale, arguments: arguments)
				}
			}

			// The source language, formatted with its own locale.
			let source = catalog.sourceLanguage
			if let localization = localizations[source], localization.isUsable {
				return render(localization, language: source, locale: Locale(identifier: source), arguments: arguments)
			}
		}

		// Not translated into the source language either. Reporting that is up to the code generator.
		return key
	}
}

// MARK: - Languages

extension Table {

	/// `language` and its parents, as Foundation defines them, with every component filled in.
	private static func parents(from language: Locale.Language) -> some Sequence<Locale.Language> {
		sequence(first: language) { language in
			// The last one, "root", is its own parent.
			language.parent.flatMap { $0 == language ? nil : $0 }
		}
		.lazy.map(maximal)
	}

	/// The languages as keys, so that every spelling finds them.
	private static func languages(of catalog: Catalog) -> [Locale.Language: String] {
		// If a catalog has both "pt" and "pt-BR", the shorter one wins.
		Dictionary(catalog.languages.sorted().map { (maximal(Locale.Language(identifier: $0)), $0) }) { first, _ in first }
	}

	/// The language with its default script and region: "pt" and "pt-BR" both become "pt-Latn-BR".
	/// `Locale.Language` compares its components as written, so they'd be different languages.
	private static func maximal(_ language: Locale.Language) -> Locale.Language {
		Locale.Language(identifier: language.maximalIdentifier)
	}
}

// MARK: - Rendering

extension Table {

	/// - Parameters:
	///   - language: The catalog language of `localization`. Its rule selects plurals: `pt-AO` reads
	///     pt-PT text, whose variants were written for pt-PT's rule.
	///   - locale: Formats the integers.
	private func render(_ localization: Catalog.Localization, language: String, locale: Locale, arguments: [Argument]) -> String {
		let rule = rules[language]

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

	/// An explicit `zero` first, then the CLDR category, then `other`.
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
