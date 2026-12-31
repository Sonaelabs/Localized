//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

/// A catalog value split into literal text and placeholders, parsed once at load time.
///
/// Supported syntax (anything else is rejected):
///
/// | Syntax       | Meaning                                                      |
/// |--------------|--------------------------------------------------------------|
/// | `%%`         | A literal `%`                                                |
/// | `%@`         | A string, inserted as is                                     |
/// | `%lld`       | An integer, formatted per locale; drives plural selection    |
/// | `%n$@`       | Positional string (1-based)                                  |
/// | `%n$lld`     | Positional integer (1-based)                                 |
/// | `%(name)@`   | Named string, also positional: `%n$(name)@`                  |
/// | `%(name)lld` | Named integer, also positional: `%n$(name)lld`               |
/// | `%#@name@`   | A named substitution, also positional: `%n$#@name@`          |
/// | `%arg`       | The substituted integer inside a substitution variant        |
///
/// Placeholder names follow Xcode 26's syntax for generated symbols. They only
/// label arguments for code generation; arguments are still matched by position.
///
/// Numbers that don't drive plurals, dates, currency and lists are formatted
/// by the caller and passed as strings.
struct Template: Decodable, Sendable {

	private enum CodingKeys: String, CodingKey {
		case value
	}

	enum Segment: Equatable, Sendable {
		case literal(String)

		/// The string at the 0-based `index` of the arguments.
		case string(index: Int, name: String? = nil)

		/// The integer at the 0-based `index` of the arguments.
		case integer(index: Int, name: String? = nil)

		/// The substitution called `name`, which knows its own argument.
		case substitution(name: String)

		/// `%arg`: the integer of the surrounding substitution.
		case argument
	}

	let segments: [Segment]

	init(from decoder: any Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		let text = try container.decode(String.self, forKey: .value)

		// Most texts have no placeholders.
		guard text.utf8.contains(UInt8(ascii: "%")) else {
			self.segments = text.isEmpty ? [] : [.literal(text)]
			return
		}

		// A `Character` can combine the end of a placeholder with a joiner or combining mark after it.
		let scalars = Array(text.unicodeScalars)
		var segments: [Segment] = []
		var literal = String.UnicodeScalarView()
		var index = 0

		/// A decoding error at `value`, naming the template.
		func corrupted(_ reason: String) -> DecodingError {
			DecodingError.dataCorruptedError(
				forKey: .value,
				in: container,
				debugDescription: "\(reason) in template '\(text)'"
			)
		}

		var sequentialCount = 0
		var hasPositions = false

		/// The 0-based index of a placeholder's argument: its position, or else the next one in order.
		func argumentIndex(for position: Int?) -> Int {
			if let position {
				hasPositions = true
				return position - 1
			}
			defer { sequentialCount += 1 }
			return sequentialCount
		}

		func flushLiteral() {
			if !literal.isEmpty {
				segments.append(.literal(String(literal)))
				literal = String.UnicodeScalarView()
			}
		}

		while index < scalars.count {
			let scalar = scalars[index]

			guard scalar == "%" else {
				literal.append(scalar)
				index += 1
				continue
			}

			let start = index
			index += 1

			// %% → literal percent sign
			if Self.matches("%", in: scalars, at: index) {
				literal.append("%")
				index += 1
				continue
			}

			// %arg → the substituted integer
			if Self.matches("arg", in: scalars, at: index) {
				flushLiteral()
				segments.append(.argument)
				index += 3
				continue
			}

			// Optional position: %n$…
			var position: Int? = nil
			let digitsStart = index
			let digits = Self.readNumber(scalars, &index)
			if let digits, Self.matches("$", in: scalars, at: index) {
				guard digits > 0 else {
					throw corrupted("Malformed placeholder at offset \(start)")
				}
				position = digits
				index += 1
			} else {
				index = digitsStart
			}

			// Optional name: %(name)… or %n$(name)…
			var name: String? = nil
			if Self.matches("(", in: scalars, at: index) {
				let nameStart = index + 1
				var nameEnd = nameStart
				while nameEnd < scalars.count, scalars[nameEnd] != ")" {
					nameEnd += 1
				}
				guard nameEnd < scalars.count, Self.isName(scalars[nameStart..<nameEnd]) else {
					throw corrupted("Malformed placeholder name at offset \(start)")
				}
				name = Self.string(scalars[nameStart..<nameEnd])
				index = nameEnd + 1
			}

			if Self.matches("@", in: scalars, at: index) {
				flushLiteral()
				segments.append(.string(index: argumentIndex(for: position), name: name))
				index += 1
				continue
			}

			if Self.matches("lld", in: scalars, at: index) {
				flushLiteral()
				segments.append(.integer(index: argumentIndex(for: position), name: name))
				index += 3
				continue
			}

			// %#@name@ (already named, so `%(name)#@…@` is rejected)
			if name == nil, Self.matches("#@", in: scalars, at: index) {
				index += 2
				let nameStart = index
				while index < scalars.count, scalars[index] != "@" {
					index += 1
				}
				guard index < scalars.count, index > nameStart else {
					throw corrupted("Unterminated substitution at offset \(start)")
				}
				let name = Self.string(scalars[nameStart..<index])
				index += 1

				flushLiteral()
				segments.append(.substitution(name: name))
				// It takes a number like any placeholder: in `%#@rooms@ for %@`, the string is argument 2.
				_ = argumentIndex(for: position)
				continue
			}

			throw corrupted("Malformed placeholder at offset \(start)")
		}

		flushLiteral()

		// Positional and sequential arguments can't be mixed: `%1$@ and %@` is ambiguous.
		guard !hasPositions || sequentialCount == 0 else {
			throw corrupted("Positional and sequential placeholders can't be mixed")
		}

		self.segments = segments
	}

	/// Whether `scalars` contains `token` starting at `index`.
	private static func matches(_ token: String, in scalars: [Unicode.Scalar], at index: Int) -> Bool {
		scalars[index...].starts(with: token.unicodeScalars)
	}

	/// The text of `scalars`.
	private static func string(_ scalars: ArraySlice<Unicode.Scalar>) -> String {
		String(String.UnicodeScalarView(scalars))
	}

	/// Whether `name` is a valid placeholder name: ASCII letters, digits and `_`, not starting with a digit.
	private static func isName(_ name: ArraySlice<Unicode.Scalar>) -> Bool {
		guard let first = name.first, first.isASCII, first.properties.isAlphabetic || first == "_" else {
			return false
		}
		return name.allSatisfy { $0.isASCII && ($0.properties.isAlphabetic || $0.properties.numericType != nil || $0 == "_") }
	}

	/// Reads ASCII digits, advancing `index`; `nil` if there are none or the number doesn't fit an `Int`.
	private static func readNumber(_ scalars: [Unicode.Scalar], _ index: inout Int) -> Int? {
		var value: Int? = nil
		while index < scalars.count, scalars[index].isASCII, let digit = Character(scalars[index]).wholeNumberValue {
			let (shifted, shiftOverflow) = (value ?? 0).multipliedReportingOverflow(by: 10)
			let (sum, addOverflow) = shifted.addingReportingOverflow(digit)
			guard !shiftOverflow, !addOverflow else {
				return nil
			}
			value = sum
			index += 1
		}
		return value
	}
}
