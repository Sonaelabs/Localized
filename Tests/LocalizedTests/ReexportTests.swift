//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Localized
import Testing

/// Uses `Locale` with `Localized` as the only import besides `Testing`.
struct ReexportTests {

	@Test func scopeLocale() {
		let german: Locale = Locale(identifier: "de")
		let scoped = german.withScope { Locale.scoped }

		#expect(scoped == german)
	}

	@Test func parseLanguages() {
		let supported = ["en", "de"].map(Locale.Language.init(identifier:))
		let parser = AcceptLanguageParser(supported: supported)
		let locales = parser.locales(from: "de-AT")

		#expect(locales.map { $0.identifier(.bcp47) } == ["de-AT"])
	}
}
