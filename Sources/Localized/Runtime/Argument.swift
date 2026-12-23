//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

/// A value inserted into a localized string.
public enum Argument: Sendable {

	/// A string replacing `%@`.
	case string(String)

	/// An integer replacing `%lld`.
	case integer(Int)
}
