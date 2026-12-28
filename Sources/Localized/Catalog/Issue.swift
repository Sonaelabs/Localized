//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

extension Catalog {

	/// A mistake in a string that decodes, but can't be rendered correctly for some language or count.
	package struct Issue: Hashable, Sendable, CustomStringConvertible {
		package let key: String

		/// The language of the localization.
		package let language: String

		package let reason: String

		package var description: String {
			"'\(key)' (\(language)): \(reason)"
		}
	}

	/// All mistakes in the catalog, sorted by key and language. For the code generator: tables don't
	/// check their catalog.
	///
	/// Missing and empty translations aren't mistakes, in any language and for any plural variant. A
	/// translation may also leave out an argument, but not add one or change its type.
	package var issues: [Issue] {
		strings.sorted { $0.key < $1.key }.flatMap { issues(of: $0.value, key: $0.key) }
	}

	private func issues(of entry: Entry, key: String) -> [Issue] {
		let localizations = (entry.localizations ?? [:])
			.filter { $0.value.isUsable }
			.sorted { $0.key < $1.key }

		var issues: [Issue] = []
		var signatures: [String: Signature] = [:]

		for (language, localization) in localizations {
			let signature = Signature(of: localization)
			signatures[language] = signature
			issues += signature.problems.map { Issue(key: key, language: language, reason: $0) }
		}

		guard let source = signatures[sourceLanguage] else {
			return issues
		}

		for (language, _) in localizations where language != sourceLanguage {
			for (index, kind) in (signatures[language]?.arguments ?? [:]).sorted(by: { $0.key < $1.key }) {
				let reason: String
				switch source.arguments[index] {
					case kind: continue
					case let expected?: reason = "Argument \(index + 1) is \(kind.rawValue), but \(expected.rawValue) in \(sourceLanguage)"
					case nil: reason = "Argument \(index + 1) doesn't exist in \(sourceLanguage)"
				}
				issues.append(Issue(key: key, language: language, reason: reason))
			}
		}

		return issues
	}
}

// MARK: - Signature

/// The arguments one localization reads, numbered like `Table` does when rendering.
private struct Signature {

	enum Kind: String {
		case string = "a string"
		case integer = "an integer"
	}

	/// The type of each argument by its 0-based index.
	private(set) var arguments: [Int: Kind] = [:]

	/// Problems within the localization.
	private(set) var problems: [String] = []

	init(of localization: Catalog.Localization) {
		switch localization {
			case .plain(let template):
				read(template)

			case .plural(let templates):
				read(templates)

				let hasInteger = templates[.other]?.segments.contains { segment in
					if case .integer = segment { true } else { false }
				}
				if hasInteger != true {
					report("The plural variant 'other' has no %lld, so nothing selects the variant")
				}

			case .substituted(let template, let substitutions):
				read(template, substitutions: substitutions)
		}
	}

	private mutating func read(_ templates: [Plural: Template], isSubstitution: Bool = false) {
		for category in Plural.allCases {
			if let template = templates[category] {
				read(template, isSubstitution: isSubstitution)
			}
		}
	}

	private mutating func read(_ template: Template, substitutions: [String: Catalog.Substitution] = [:], isSubstitution: Bool = false) {
		var next = 0

		/// The argument index of a placeholder: its position, or the next sequential index.
		func index(for position: Int?) -> Int {
			if let position {
				return position - 1
			}
			defer { next += 1 }
			return next
		}

		for segment in template.segments {
			switch segment {
				case .literal:
					break

				case .string(let position, _):
					add(.string, at: index(for: position))

				case .integer(let position, _):
					add(.integer, at: index(for: position))

				case .substitution(let name, let position):
					_ = index(for: position)

					guard let substitution = substitutions[name] else {
						report("The substitution '\(name)' isn't defined")
						continue
					}
					add(.integer, at: substitution.argNum - 1)
					read(substitution.templates, isSubstitution: true)

				case .argument:
					if !isSubstitution {
						report("%arg is used outside a substitution")
					}
			}
		}
	}

	private mutating func add(_ kind: Kind, at index: Int) {
		if let existing = arguments[index], existing != kind {
			report("Argument \(index + 1) is used as both a string and an integer")
		} else {
			arguments[index] = kind
		}
	}

	private mutating func report(_ problem: String) {
		if !problems.contains(problem) {
			problems.append(problem)
		}
	}
}
