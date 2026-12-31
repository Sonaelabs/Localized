//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import Localized
import Testing

/// Has the same name as the package's `Table`: the generated code has to compile next to it.
struct Table {}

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

	@Test("Named arguments keep their place when a translation reorders them")
	func reorderedArguments() {
		Locale(identifier: "en").withScope {
			#expect(String.localized.texts.bookingSummary(guest: "Ada", room: "Room A", studio: "North") == "Ada booked Room A in North")
		}
		Locale(identifier: "de").withScope {
			#expect(String.localized.texts.bookingSummary(guest: "Ada", room: "Room A", studio: "North") == "North: Ada hat Room A gebucht")
		}
	}

	@Test("Each substitution selects its variant with its own argument")
	func substitutions() {
		Locale(identifier: "en").withScope {
			#expect(String.localized.texts.availability(rooms: 1, guests: 1, "North") == "1 room for 1 guest at North")
			#expect(String.localized.texts.availability(rooms: 1, guests: 2, "North") == "1 room for 2 guests at North")
			#expect(String.localized.texts.availability(rooms: 2, guests: 1, "North") == "2 rooms for 1 guest at North")
			#expect(String.localized.texts.availability(rooms: 2, guests: 2, "North") == "2 rooms for 2 guests at North")
		}
		Locale(identifier: "de").withScope {
			#expect(String.localized.texts.availability(rooms: 1, guests: 1, "North") == "North: 1 Raum für 1 Gast")
			#expect(String.localized.texts.availability(rooms: 1, guests: 2, "North") == "North: 1 Raum für 2 Gäste")
			#expect(String.localized.texts.availability(rooms: 2, guests: 1, "North") == "North: 2 Räume für 1 Gast")
			#expect(String.localized.texts.availability(rooms: 2, guests: 2, "North") == "North: 2 Räume für 2 Gäste")
		}
	}

	@Test("An escaped percent sign follows a number")
	func percentSign() {
		Locale(identifier: "en").withScope {
			#expect(String.localized.texts.discount(20) == "20% off")
		}
		Locale(identifier: "de").withScope {
			#expect(String.localized.texts.discount(20) == "20 % Rabatt")
		}
	}

	@Test("Quotes and line breaks work in keys and texts")
	func quotesAndLineBreaks() {
		Locale(identifier: "en").withScope {
			#expect(String.localized.texts.sayHi == "She said \"hi\".\nThen she left.")
		}
		Locale(identifier: "de").withScope {
			#expect(String.localized.texts.sayHi == "Sie sagte „hi“.\nDann ging sie.")
		}
	}
}
