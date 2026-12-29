//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

extension Catalog {

	/// An argument that a key takes, for the code generator.
	package struct Parameter: Hashable, Sendable {

		package enum Kind: String, Sendable {
			case string = "a string"
			case integer = "an integer"
		}

		/// The name in the text: `user` for `%(user)@`, `rooms` for `%#@rooms@`. Without one, `nil`.
		package let name: String?

		package let kind: Kind
	}

	/// The arguments that `key` takes, in the order `Table.localize` expects them. Only the text in the
	/// source language counts.
	///
	/// - Returns: `nil` if the key has no text in the source language, or if that text has a mistake,
	///   see `issues`.
	package func parameters(of key: String) -> [Parameter]? {
		guard let source = strings[key]?.localizations?[sourceLanguage], !source.isEmpty else {
			return nil
		}

		let signature = Signature(of: source)
		guard signature.problems.isEmpty, signature.skipped == nil else {
			return nil
		}

		return signature.parameters.sorted { $0.key < $1.key }.map(\.value)
	}
}
