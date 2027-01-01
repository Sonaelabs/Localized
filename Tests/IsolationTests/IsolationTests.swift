//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import Localized
import Testing

/// Everything in this target is isolated to the main actor by default, see `Package.swift`.
struct IsolationTests {

	/// If the generated code belonged to the main actor, this wouldn't compile.
	private nonisolated func texts() -> [String] {
		[String.localized.isolation.title, String.localized.isolation.greeting(name: "Ada")]
	}

	@Test("Nonisolated code can use the generated texts")
	func nonisolatedCode() {
		Locale(identifier: "en").withScope {
			#expect(texts() == ["Welcome", "Hello Ada"])
		}
	}
}
