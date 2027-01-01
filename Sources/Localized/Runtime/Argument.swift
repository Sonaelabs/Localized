//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

/// A value inserted into a localized string.
public enum Argument: Sendable {
	case string(String)
	case integer(Int)
}
