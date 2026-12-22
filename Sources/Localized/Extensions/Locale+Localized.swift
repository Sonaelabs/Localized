//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

extension Locale {

	@TaskLocal private static var storage: Locale?

	/// The locale of the current task's localization scope.
	///
	/// Reading it outside a scope is a programming error: debug builds stop, and release builds
	/// fall back to English.
	///
	/// Set per request or job with `withScope(_:)`. Localized's tables use it, and so does any code
	/// that reads it explicitly. Foundation's own defaults (`formatted()`, `Locale.current`) don't.
	///
	/// Its language selects the translation, and the whole locale formats values: `de-AU` is German
	/// text with Australian formatting. Nested scopes shadow outer ones, and child tasks inherit the
	/// value (`async let`, task groups, `Task {}`), except `Task.detached`.
	public static var scoped: Locale {
		guard let storage else {
			assertionFailure("Locale.scoped read outside withScope(_:)")
			return .init(identifier: "en")
		}

		return storage
	}

	/// Runs `operation` with this locale as `Locale.scoped`.
	public func withScope<Result>(_ operation: () throws -> Result) rethrows -> Result {
		try Self.$storage.withValue(self, operation: operation)
	}

	/// Runs `operation` with this locale as `Locale.scoped`, on the caller's executor.
	nonisolated(nonsending) public func withScope<Result>(_ operation: nonisolated(nonsending) () async throws -> Result) async rethrows -> Result {
		try await Self.$storage.withValue(self, operation: operation)
	}
}
