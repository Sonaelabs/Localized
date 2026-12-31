//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

extension Catalog {

	/// A problem in a string that decodes, but can't be shown correctly for some language or count.
	package struct Issue: Sendable, CustomStringConvertible {

		package enum Severity: String, Sendable {
			case warning
			case error
		}

		package let key: String
		package let language: String

		/// Errors stop the build.
		package let severity: Severity

		package let reason: String

		package var description: String {
			"'\(key)' (\(language)): \(reason)"
		}
	}

	/// Everything that's wrong in the catalog: first the mistakes, then the missing texts. The code
	/// generator prints them, and `Table.problems(in:bundle:)` returns them to tests.
	package var problems: [Issue] {
		issues + missingTexts
	}

	/// All mistakes in the catalog, sorted by key and language. Part of `problems`: tables don't check
	/// their catalog when they localize.
	///
	/// Missing and empty texts aren't mistakes, see `missingTexts`. A translation may also reorder and
	/// leave out arguments, but not add one, change its type or swap its name. Keys without text in the
	/// source language aren't checked.
	///
	/// If the catalog has two spellings of a language, such as "pt" and "pt-BR", each text in the one
	/// that isn't used is a mistake.
	package var issues: [Issue] {
		let languages = Languages(of: self)
		let spellings = self.languages.reduce(into: [:]) { spellings, language in
			spellings[language] = languages.spelling(of: language)
		}

		return strings.sorted { $0.key < $1.key }.flatMap { issues(of: $0.value, key: $0.key, spellings: spellings) }
	}

	/// - Parameter spellings: The spelling that tables use for each language of the catalog.
	private func issues(of entry: Entry, key: String, spellings: [String: String]) -> [Issue] {
		guard let source = entry.localizations?[sourceLanguage], !source.isEmpty else {
			return []
		}

		let expected = Signature(of: source)
		let localizations = (entry.localizations ?? [:])
			.filter { !$0.value.isEmpty }
			.sorted { $0.key < $1.key }

		return localizations.flatMap { language, localization in
			let signature = Signature(of: localization)
			var errors: [String] = []
			var reasons = signature.problems

			if language != sourceLanguage {
				let swapped = swappedNames(of: signature, with: expected)
				let others = signature.parameters.filter { swapped[$0.key] == nil }

				errors = swapped.sorted { $0.key < $1.key }.flatMap(\.value)
				reasons += mismatches(of: others, with: expected.parameters)
			} else if reasons.isEmpty, let skipped = signature.skipped {
				// Translations may leave out arguments. An undefined substitution also leaves a gap, but is
				// already reported.
				reasons.append("Argument \(skipped + 1) is skipped, so its type is unknown")
			}

			if let used = spellings[language], used != language {
				reasons.append("The translation is ignored, because the catalog also has \(used)")
			}

			return errors.map { Issue(key: key, language: language, severity: .error, reason: $0) }
				+ reasons.map { Issue(key: key, language: language, severity: .warning, reason: $0) }
		}
	}

	/// Describes the names in a translation that belong to another argument in the source language, by the
	/// 0-based index of the argument. Arguments are matched by position, so readers would see the wrong value.
	///
	/// Names that the source language doesn't have only label an argument, and can be translated.
	private func swappedNames(of signature: Signature, with expected: Signature) -> [Int: [String]] {
		signature.names.reduce(into: [:]) { swapped, argument in
			let (index, names) = argument

			for name in names where expected.names[index]?.contains(name) != true {
				if let other = expected.names.filter({ $0.value.contains(name) }).keys.min() {
					swapped[index, default: []].append("Argument \(index + 1) is called '\(name)', but '\(name)' is argument \(other + 1) in \(sourceLanguage)")
				}
			}
		}
	}

	/// Describes the arguments of a translation that the source language doesn't have, or has with another type.
	private func mismatches(of parameters: [Int: Parameter], with expected: [Int: Parameter]) -> [String] {
		parameters.sorted { $0.key < $1.key }.compactMap { index, parameter in
			let kind = parameter.kind

			return switch expected[index]?.kind {
				case kind: nil
				case let expected?: "Argument \(index + 1) is \(kind.rawValue), but \(expected.rawValue) in \(sourceLanguage)"
				case nil: "Argument \(index + 1) doesn't exist in \(sourceLanguage)"
			}
		}
	}
}
