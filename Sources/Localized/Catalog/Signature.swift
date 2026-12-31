//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

/// The arguments one localization reads.
struct Signature {

	/// The arguments by their 0-based index.
	private(set) var parameters: [Int: Catalog.Parameter] = [:]

	/// All names of each argument by its 0-based index. Plural variants can use different ones.
	private(set) var names: [Int: [String]] = [:]

	/// The 0-based indices of the integers that select plural variants, as the count of the text or of a
	/// substitution.
	private(set) var counts: Set<Int> = []

	private(set) var problems: [String] = []

	/// The 0-based index of the first argument that isn't used although a later one is: 1 for
	/// `%1$@ and %3$@`.
	var skipped: Int? {
		parameters.keys.sorted().enumerated().first { $0.offset != $0.element }?.offset
	}

	init(of localization: Catalog.Localization) {
		switch localization {
			case .plain(let template):
				read(template)

			case .plural(let templates):
				read(templates)

				// Tables use the first %lld in `other`, too.
				let count = templates[.other]?.segments.lazy.compactMap { segment in
					if case .integer(let index, _) = segment { index } else { nil }
				}.first
				if let count {
					counts.insert(count)
				} else {
					report("The plural variant 'other' has no %lld, so nothing selects the variant")
				}

			case .substituted(let template, let substitutions):
				read(template, substitutions: substitutions)
		}
	}

	private mutating func read(_ templates: [Plural.Category: Template], isSubstitution: Bool = false) {
		for category in Plural.Category.allCases {
			if let template = templates[category] {
				read(template, isSubstitution: isSubstitution)
			}
		}
	}

	private mutating func read(_ template: Template, substitutions: [String: Catalog.Substitution] = [:], isSubstitution: Bool = false) {
		for segment in template.segments {
			switch segment {
				case .literal:
					break

				case .string(let index, let name):
					add(.string, name: name, at: index)

				case .integer(let index, let name):
					add(.integer, name: name, at: index)

				case .substitution(let name):
					guard let substitution = substitutions[name] else {
						report("The substitution '\(name)' isn't defined")
						continue
					}
					add(.integer, name: name, at: substitution.argNum - 1)
					counts.insert(substitution.argNum - 1)
					read(substitution.templates, isSubstitution: true)

				case .argument:
					if !isSubstitution {
						report("%arg is used outside a substitution")
					}
			}
		}
	}

	/// Several placeholders can use the same argument. The first name counts.
	private mutating func add(_ kind: Catalog.Parameter.Kind, name: String?, at index: Int) {
		let existing = parameters[index]

		if let name, names[index]?.contains(name) != true {
			names[index, default: []].append(name)
		}

		if let existing, existing.kind != kind {
			report("Argument \(index + 1) is used as both a string and an integer")
		} else {
			parameters[index] = Catalog.Parameter(name: existing?.name ?? name, kind: kind)
		}
	}

	private mutating func report(_ problem: String) {
		if !problems.contains(problem) {
			problems.append(problem)
		}
	}
}
