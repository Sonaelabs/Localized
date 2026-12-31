//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import LocalizedGenerator
import Testing

struct CommandTests {

	/// Writes a catalog with this German translation of `%(guest)@ booked %(room)@`, and a key without German
	/// text, to a new folder.
	private func folder(german: String) throws -> URL {
		let folder = FileManager.default.temporaryDirectory.appending(path: "CommandTests-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

		let json = """
			{ "sourceLanguage": "en", "version": "1.0", "strings": {
			"login": { "localizations": { "en": { "stringUnit": { "value": "Login" } } } },
			"summary": { "localizations": {
			"de": { "stringUnit": { "value": "\(german)" } },
			"en": { "stringUnit": { "value": "%(guest)@ booked %(room)@" } }
			} } } }
			"""
		try Data(json.utf8).write(to: folder.appending(path: "Texts.xcstrings"))
		return folder
	}

	@Test("Errors stop the generator after all messages, without a Swift file")
	func errors() async throws {
		let folder = try folder(german: "%(room)@: gebucht von %(guest)@")
		defer {
			try? FileManager.default.removeItem(at: folder)
		}

		let result = await #expect(processExitsWith: .exitCode(1), observing: [\.standardOutputContent]) { [folder = folder as URL] in
			try Command.generate(from: folder.appending(path: "Texts.xcstrings"), to: folder.appending(path: "Texts.swift"))
		}
		let output = String(decoding: try #require(result).standardOutputContent, as: UTF8.self)

		#expect(output.contains("Texts.xcstrings:4: error: 'summary' (de): Argument 1 is called 'room', but 'room' is argument 2 in en"))
		#expect(output.contains("Texts.xcstrings:4: error: 'summary' (de): Argument 2 is called 'guest', but 'guest' is argument 1 in en"))
		#expect(output.contains("Texts.xcstrings:2: warning: 'login' (de): The translation is missing"))
		#expect(!FileManager.default.fileExists(atPath: folder.appending(path: "Texts.swift").path(percentEncoded: false)))
	}

	@Test("Warnings don't stop the generator")
	func warnings() throws {
		let folder = try folder(german: "%2$(room)@: gebucht von %1$(guest)@")
		defer {
			try? FileManager.default.removeItem(at: folder)
		}

		let output = folder.appending(path: "Texts.swift")
		try Command.generate(from: folder.appending(path: "Texts.xcstrings"), to: output)

		#expect(try String(contentsOf: output, encoding: .utf8).contains("static func summary(guest: String, room: String)"))
	}
}
