//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

/// A struct representing a string catalog file.
package struct Catalog: Decodable, Sendable {

	private enum CodingKeys: String, CodingKey {
		case sourceLanguage
		case version
		case strings
	}

	/// A localized entry in a string catalog.
	package struct Entry: Decodable, Sendable {
		package typealias Localizations = [String: Localization]

		/// Context for translators, e.g. what each placeholder contains.
		package let comment: String?

		package let localizations: Localizations?
	}

	// MARK: -

	static let supportedVersions: Set<String> = ["1.0"]

	package let sourceLanguage: String
	package let strings: [String: Entry]

	package init(from decoder: any Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		let version = try container.decode(String.self, forKey: .version)

		guard Self.supportedVersions.contains(version) else {
			throw DecodingError.dataCorruptedError(
				forKey: .version,
				in: container,
				debugDescription: "Unsupported catalog version '\(version)', supported: \(Self.supportedVersions.sorted())"
			)
		}

		self.sourceLanguage = try container.decode(String.self, forKey: .sourceLanguage)
		self.strings = try container.decode([String: Entry].self, forKey: .strings)
	}
}
