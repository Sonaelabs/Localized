//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

extension Catalog {

	/// A problem in a string that decodes, but can't be shown correctly for some language or count.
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
	/// Missing and empty texts aren't mistakes, see `missingTexts`. A translation may also reorder and
	/// leave out arguments, but not add one or change its type. Keys without text in the source language
	/// aren't checked.
	package var issues: [Issue] {
		strings.sorted { $0.key < $1.key }.flatMap { issues(of: $0.value, key: $0.key) }
	}

	private func issues(of entry: Entry, key: String) -> [Issue] {
		let localizations = (entry.localizations ?? [:])
			.filter { !$0.value.isEmpty }
			.sorted { $0.key < $1.key }

		guard localizations.contains(where: { $0.key == sourceLanguage }) else {
			return []
		}

		var issues: [Issue] = []
		var signatures: [String: Signature] = [:]

		for (language, localization) in localizations {
			let signature = Signature(of: localization)
			signatures[language] = signature
			issues += signature.problems.map { Issue(key: key, language: language, reason: $0) }

			// Translations may leave out arguments. An undefined substitution also leaves a gap, but is
			// already reported.
			if language == sourceLanguage, signature.problems.isEmpty, let skipped = signature.skipped {
				issues.append(Issue(key: key, language: language, reason: "Argument \(skipped + 1) is skipped, so its type is unknown"))
			}
		}

		guard let source = signatures[sourceLanguage] else {
			return issues
		}

		for (language, _) in localizations where language != sourceLanguage {
			for (index, parameter) in (signatures[language]?.parameters ?? [:]).sorted(by: { $0.key < $1.key }) {
				let kind = parameter.kind
				let reason: String
				switch source.parameters[index]?.kind {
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
