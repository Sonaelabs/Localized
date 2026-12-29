//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import Localized
import Testing

/// Uses the code that `LocalizedPlugin` generated for this target. If it didn't run, this doesn't compile.
struct PluginTests {

	@Test("Generated code loads its catalog from the bundle")
	func generated() {
		Locale(identifier: "de").withScope {
			#expect(String.localized.texts.loginTitle == "Anmelden")
			#expect(String.localized.texts.greeting(name: "Ada") == "Hallo Ada")
			#expect(String.localized.texts.rooms(1) == "1 Raum")
			#expect(String.localized.texts.rooms(2) == "2 Räume")
		}
	}
}
