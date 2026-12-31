//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

extension Catalog {

	/// A problem in a string that decodes, but can't be shown correctly for some language or count.
	package struct Issue: Sendable, CustomStringConvertible {
		package let key: String
		package let language: String
		package let reason: String

		package var description: String {
			"'\(key)' (\(language)): \(reason)"
		}
	}

	/// Everything that's wrong in the catalog: first the mistakes, then the missing texts. The code
	/// generator prints them as warnings, and `Table.problems(in:bundle:)` returns them to tests.
	package var problems: [Issue] {
		issues + missingTexts
	}

	/// All mistakes in the catalog, sorted by key and language. Part of `problems`: tables don't check
	/// their catalog when they localize.
	///
	/// Missing and empty texts aren't mistakes, see `missingTexts`. A translation may also reorder and
	/// leave out arguments, but not add one or change its type. Keys without text in the source language
	/// aren't checked.
	package var issues: [Issue] {
		strings.sorted { $0.key < $1.key }.flatMap { issues(of: $0.value, key: $0.key) }
	}

	private func issues(of entry: Entry, key: String) -> [Issue] {
		guard let source = entry.localizations?[sourceLanguage], !source.isEmpty else {
			return []
		}

		let expected = Signature(of: source).parameters
		let localizations = (entry.localizations ?? [:])
			.filter { !$0.value.isEmpty }
			.sorted { $0.key < $1.key }

		return localizations.flatMap { language, localization in
			let signature = Signature(of: localization)
			var reasons = signature.problems

			if language != sourceLanguage {
				reasons += mismatches(of: signature.parameters, with: expected)
			} else if reasons.isEmpty, let skipped = signature.skipped {
				// Translations may leave out arguments. An undefined substitution also leaves a gap, but is
				// already reported.
				reasons.append("Argument \(skipped + 1) is skipped, so its type is unknown")
			}

			return reasons.map { Issue(key: key, language: language, reason: $0) }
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
