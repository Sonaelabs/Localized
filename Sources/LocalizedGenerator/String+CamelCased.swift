//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

extension String {

	/// The text as a Swift name, derived like Xcode does: `loginTitle` for `login.title`.
	var camelCased: String {
		// Scalars, because a joiner after a placeholder would combine with its last character.
		// `\w` then leaves out the marks and joiners inside substitution names, so they are listed.
		let placeholder = /%(?:\d+\$)?(?:\(\w+\))?(?:@|lld|#@[\w\p{M}\u{200C}\u{200D}]+@|%)/.matchingSemantics(.unicodeScalar)
		let text = replacing(placeholder, with: " ")
		let name = text.words.map { ($0.isAcronym ? $0.lowercased() : $0).capitalizedFirst }.joined()

		return text.hasPrefix("_") ? "_" + name : name.prefix(1).lowercased() + name.dropFirst()
	}
}

// MARK: - Words

private extension String {

	enum Kind {
		case letter
		case digit

		init?(_ character: Character) {
			if character.isLetter {
				self = .letter
			} else if character.isNumber {
				self = .digit
			} else {
				return nil
			}
		}
	}

	/// The runs of letters and the runs of digits. Apostrophes don't separate: "don't" is one word.
	var words: [String] {
		var words: [String] = []
		var previous: Kind?

		for character in self where character != "'" && character != "’" {
			let kind = Kind(character)
			if let kind {
				if kind == previous {
					words[words.count - 1].append(character)
				} else {
					words.append(String(character))
				}
			}
			previous = kind
		}

		return words
	}

	/// Whether a word starts with two uppercase letters: "URL", but also "URLSession".
	var isAcronym: Bool {
		count > 1 && prefix(2).allSatisfy(\.isUppercase)
	}

	/// The word with an uppercase first letter. Unlike `capitalized`, it keeps the others: "userID" → "UserID".
	var capitalizedFirst: String {
		prefix(1).uppercased() + dropFirst()
	}
}
