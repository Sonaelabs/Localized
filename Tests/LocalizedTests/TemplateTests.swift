//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
@testable import Localized
import Testing

struct TemplateTests {

	/// Decodes `{ "value": text }` like a catalog string unit.
	private func parse(_ text: String) throws -> Template {
		let json = try JSONEncoder().encode(["value": text])
		return try JSONDecoder().decode(Template.self, from: json)
	}

	/// The debug description of the decoding error thrown for `text`, or `nil` if none was thrown.
	private func failure(_ text: String) -> String? {
		do {
			_ = try parse(text)
			return nil
		} catch let DecodingError.dataCorrupted(context) {
			return context.debugDescription
		} catch {
			return "Unexpected error: \(error)"
		}
	}

	// MARK: Supported syntax

	@Test("Parses templates into segments", arguments: [
		("", []),
		("Sign in", [.literal("Sign in")]),
		("Remove %@", [.literal("Remove "), .string(index: 0)]),
		("%lld bookings", [.integer(index: 0), .literal(" bookings")]),
		("%1$@ nach %2$@ verschoben", [.string(index: 0), .literal(" nach "), .string(index: 1), .literal(" verschoben")]),
		("%2$lld of %1$lld", [.integer(index: 1), .literal(" of "), .integer(index: 0)]),
		("%#@sessions@ in %#@rooms@", [.substitution(name: "sessions"), .literal(" in "), .substitution(name: "rooms")]),
		("%1$#@sessions@", [.substitution(name: "sessions")]),
		("%#@rooms@ for %@", [.substitution(name: "rooms"), .literal(" for "), .string(index: 1)]),
		("%@, %lld, %@", [.string(index: 0), .literal(", "), .integer(index: 1), .literal(", "), .string(index: 2)]),
		("%arg rooms", [.argument, .literal(" rooms")]),
		("Remove %(name)@", [.literal("Remove "), .string(index: 0, name: "name")]),
		("%(count)lld videos", [.integer(index: 0, name: "count"), .literal(" videos")]),
		("%1$(friendsPosts)lld - %2$(curatedPosts)lld", [.integer(index: 0, name: "friendsPosts"), .literal(" - "), .integer(index: 1, name: "curatedPosts")]),
		("%2$(room)@ for %1$(_title)@", [.string(index: 1, name: "room"), .literal(" for "), .string(index: 0, name: "_title")]),
		("Hi %(firstName2)@!", [.literal("Hi "), .string(index: 0, name: "firstName2"), .literal("!")]),
		("%(first)@%(second)@", [.string(index: 0, name: "first"), .string(index: 1, name: "second")]),
		("%(percent)lld%% off", [.integer(index: 0, name: "percent"), .literal("% off")]),
		("%(name)@ and %@", [.string(index: 0, name: "name"), .literal(" and "), .string(index: 1)]),
		("%(count)lld in %#@rooms@", [.integer(index: 0, name: "count"), .literal(" in "), .substitution(name: "rooms")]),
	] as [(String, [Template.Segment])])
	func parses(text: String, segments: [Template.Segment]) throws {
		let template = try parse(text)

		#expect(template.segments == segments)
	}

	@Test("Unescapes %% and merges it into the surrounding literal")
	func percent() throws {
		let template = try parse("100%% sure")

		#expect(template.segments == [.literal("100% sure")])
	}

	@Test("Keeps non-ASCII text intact")
	func unicode() throws {
		let template = try parse("Größe: ½ Tag – „%@“")

		#expect(template.segments == [.literal("Größe: ½ Tag – „"), .string(index: 0), .literal("“")])
	}

	@Test("Accepts a zero-width non-joiner after a placeholder", arguments: [
		("%@\u{200C}ها", [.string(index: 0), .literal("\u{200C}ها")]),
		("%lld\u{200C}ها", [.integer(index: 0), .literal("\u{200C}ها")]),
		("%1$@\u{200C}ها", [.string(index: 0), .literal("\u{200C}ها")]),
		("%(name)@\u{200C}ها", [.string(index: 0, name: "name"), .literal("\u{200C}ها")]),
		("%#@name@\u{200C}ها", [.substitution(name: "name"), .literal("\u{200C}ها")]),
		("%arg\u{200C}ها", [.argument, .literal("\u{200C}ها")]),
		("%%\u{200C}ها", [.literal("%\u{200C}ها")]),
	] as [(String, [Template.Segment])])
	func joiner(text: String, segments: [Template.Segment]) throws {
		let template = try parse(text)

		#expect(template.segments == segments)
	}

	@Test("Keeps the scalars of literal text", arguments: [
		"👩‍👩‍👧 🇩🇪 👍🏽 1️⃣",
		"e\u{301} \u{E9}",
		"one\r\ntwo\nthree\r",
	])
	func scalars(text: String) throws {
		let template = try parse("\(text)%@\(text)")

		try #require(template.segments.count == 3)
		#expect(template.segments[1] == .string(index: 0))
		for segment in [template.segments[0], template.segments[2]] {
			guard case let .literal(literal) = segment else {
				Issue.record("\(segment) isn't a literal")
				continue
			}
			// Strings are equal if they are canonically equivalent, so compare the scalars.
			#expect(Array(literal.unicodeScalars) == Array(text.unicodeScalars))
		}
	}

	// MARK: Rejected syntax

	@Test("Rejects unsupported placeholders", arguments: [
		"%",
		"100%",
		"%d",
		"%ld",
		"%i",
		"%.1f",
		"%s",
		"%0$@",
		"%9223372036854775808$@",
		"%99999999999999999999$lld",
		"%1$",
		"%1$d",
		"%(name)",
		"%(name)d",
		"%(name)#@rooms@",
	])
	func rejectsUnsupported(text: String) {
		let message = failure(text)

		#expect(message?.contains("Malformed placeholder") == true, "\(text): \(message ?? "no error")")
	}

	@Test("Rejects invalid placeholder names", arguments: [
		"%()@",
		"%(name@",
		"%(1st)@",
		"%(first name)@",
		"%(näme)@",
	])
	func rejectsName(text: String) {
		let message = failure(text)

		#expect(message?.contains("Malformed placeholder name at offset 0") == true, "\(text): \(message ?? "no error")")
	}

	@Test("Reports the offset of a malformed placeholder name")
	func nameOffset() {
		let message = failure("Remove %(1st)@")

		#expect(message?.contains("Malformed placeholder name at offset 7") == true, "\(message ?? "no error")")
	}

	@Test("Rejects mixing positional and sequential named arguments")
	func rejectsMixedNamed() {
		let message = failure("%1$(room)@ and %(title)@")

		#expect(message?.contains("can't be mixed") == true, "\(message ?? "no error")")
	}

	@Test("Rejects unterminated or empty substitutions", arguments: ["%#@open", "%#@@"])
	func rejectsSubstitution(text: String) {
		let message = failure(text)

		#expect(message?.contains("Unterminated substitution at offset 0") == true, "\(text): \(message ?? "no error")")
	}

	@Test("Rejects mixing positional and sequential arguments")
	func rejectsMixed() {
		let message = failure("%1$@ and %@")

		#expect(message?.contains("can't be mixed") == true, "\(message ?? "no error")")
	}

	@Test("Reports the offset of the failing placeholder")
	func offset() {
		let message = failure("Remove %d")

		#expect(message?.contains("offset 7") == true, "\(message ?? "no error")")
	}

	@Test("Counts the offset in scalars")
	func scalarOffset() {
		let message = failure("e\u{301}\r\n%d")

		#expect(message?.contains("offset 4") == true, "\(message ?? "no error")")
	}

	@Test("Names the template in the error")
	func namesTemplate() {
		let message = failure("Remove %d")

		#expect(message?.contains("'Remove %d'") == true, "\(message ?? "no error")")
	}
}
