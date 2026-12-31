//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import Localized

/// Messages about a catalog file, in the format that builds and Xcode show: `path:line: warning: text`.
struct Diagnostics {

	let path: String
	let data: Data

	/// A warning or error for each mistake and each missing text.
	func messages(for catalog: Catalog) -> [String] {
		let problems = catalog.problems
		guard !problems.isEmpty else {
			return []
		}

		let lines = Lines(of: data)
		return problems.map { "\(path):\(lines.line(key: $0.key, language: $0.language)): \($0.severity.rawValue): \($0)" }
	}

	/// The message for an error while decoding the catalog.
	func message(for error: DecodingError) -> String {
		let context: DecodingError.Context? = switch error {
			case .typeMismatch(_, let context), .valueNotFound(_, let context), .keyNotFound(_, let context), .dataCorrupted(let context): context
			@unknown default: nil
		}

		let reason = context?.debugDescription ?? error.localizedDescription

		// The path of a text: strings → key → localizations → language → …
		let names = context?.codingPath.map(\.stringValue) ?? []
		guard names.count > 1 else {
			return "\(path): error: \(reason)"
		}

		let key = names[1]
		let language = names.count > 3 ? names[3] : nil
		let line = Lines(of: data).line(key: key, language: language)
		let subject = language.map { "'\(key)' (\($0))" } ?? "'\(key)'"

		return "\(path):\(line): error: \(subject): \(reason)"
	}
}
