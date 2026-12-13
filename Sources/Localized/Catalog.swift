//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

public struct Catalog: Decodable, Sendable {

	public struct Unit: Decodable, Sendable {
		public let value: String
	}

	public struct Variations: Decodable, Sendable {
		public let plural: [Plural.Category: Variant]?
	}

	public struct Variant: Decodable, Sendable {
		public let unit: Unit?
	}

	public struct Substitution: Decodable, Sendable {
		public let argNum: Int
		public let formatSpecifier: String
		public let variations: Variations
	}

	public struct Localization: Decodable, Sendable {
		public let unit: Unit?
		public let variations: Variations?
		public let substitutions: [String: Substitution]?
	}

	public struct Entry: Decodable, Sendable {
		public let localizations: [String: Localization]?
	}

	private enum CodingKeys: CodingKey {
		case sourceLanguage
		case version
		case strings
	}

	public let sourceLanguage: String
	public let version: String
	public let strings: [String: Entry]

	public init(from decoder: any Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		self.sourceLanguage = try container.decode(String.self, forKey: .sourceLanguage)
		self.version = try container.decode(String.self, forKey: .version)
		self.strings = try container.decode([String : Entry].self, forKey: .strings)
	}
}
