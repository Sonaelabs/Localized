//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import Localized
import Testing

struct CatalogTests {

	@Test func example() throws {
		let decoder = JSONDecoder()

		let data = try Fixture.data(for: "Test")
		let catalog = try decoder.decode(Catalog.self, from: data)


		#expect(catalog.sourceLanguage == "en")
		#expect(catalog.version == "1.0")
		#expect(catalog.strings.count == 14)
	}
}
