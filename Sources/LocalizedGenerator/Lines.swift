//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation

/// The lines of keys and languages in a catalog file. `JSONDecoder` doesn't tell them.
struct Lines {

	/// The line of each JSON key by its path: `["strings", "login.title", "localizations", "de"]`.
	private var lines: [[String]: Int] = [:]

	init(of data: Data) {
		var path: [String] = []
		var line = 1
		var text: [UInt8] = []
		var isInText = false
		var isEscaped = false

		for byte in data {
			if isInText {
				if byte == UInt8(ascii: "\""), !isEscaped {
					isInText = false
				} else {
					text.append(byte)
					isEscaped = byte == UInt8(ascii: "\\") && !isEscaped
				}
				continue
			}

			switch byte {
				case UInt8(ascii: "\n"):
					line += 1
				case UInt8(ascii: "\""):
					text = []
					isInText = true
				// The text before a colon is a key.
				case UInt8(ascii: ":") where (1...Self.depth).contains(path.count):
					path[path.count - 1] = Self.decoded(text)
					lines[path] = lines[path] ?? line
				case UInt8(ascii: "{"), UInt8(ascii: "["):
					path.append("")
				case UInt8(ascii: "}"), UInt8(ascii: "]"):
					_ = path.popLast()
				default:
					break
			}
		}
	}

	/// The line of `language` in `key`, or else the line of `key`. 1 if the file has neither.
	func line(key: String, language: String?) -> Int {
		let path = ["strings", key]
		let languageLine = language.flatMap { lines[path + ["localizations", $0]] }

		return languageLine ?? lines[path] ?? 1
	}

	/// The languages are on the fourth level, and nothing below is needed.
	private static let depth = 4

	/// A JSON text without its quotes, such as `Say \"hi\"`.
	private static func decoded(_ text: [UInt8]) -> String {
		let text = String(decoding: text, as: UTF8.self)
		guard text.contains("\\") else {
			return text
		}
		return (try? JSONDecoder().decode(String.self, from: Data("\"\(text)\"".utf8))) ?? text
	}
}
