//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

public enum Plural: Sendable {

	public enum Category: String, Decodable, CodingKeyRepresentable, Sendable {
		case zero
		case one
		case two
		case few
		case many
		case other
	}
}
