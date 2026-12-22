//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation
import Localized
import Testing

struct LocaleScopedTests {

	private let austrian = Locale(identifier: "de-AT")
	private let japanese = Locale(identifier: "ja-JP")

	private struct Failure: Error {}

	// MARK: Outside a scope

	@Test("Reading outside a scope stops in debug builds")
	func outside() async {
		await #expect(processExitsWith: .failure) {
			_ = Locale.scoped
		}
	}

	// MARK: Binding

	@Test("A synchronous scope binds the locale")
	func synchronous() {
		let scoped = austrian.withScope { Locale.scoped }

		#expect(scoped == austrian)
	}

	@Test("An asynchronous scope binds the locale across suspension points")
	func asynchronous() async {
		let scoped = await austrian.withScope {
			await Task.yield()
			return Locale.scoped
		}

		#expect(scoped == austrian)
	}

	@Test("The result is returned")
	func result() {
		#expect(austrian.withScope { 42 } == 42)
	}

	// MARK: Nesting

	@Test("An inner scope shadows the outer one, which is restored afterwards")
	func nesting() {
		austrian.withScope {
			#expect(Locale.scoped == austrian)

			japanese.withScope {
				#expect(Locale.scoped == japanese)
			}

			#expect(Locale.scoped == austrian)
		}
	}

	@Test("The outer scope is restored after an inner scope throws")
	func nestingThrows() {
		austrian.withScope {
			#expect(throws: Failure.self) {
				try japanese.withScope { throw Failure() }
			}

			#expect(Locale.scoped == austrian)
		}
	}

	// MARK: Errors

	@Test("Errors propagate out of the scope")
	func errors() async {
		#expect(throws: Failure.self) {
			try austrian.withScope { throw Failure() }
		}

		await #expect(throws: Failure.self) {
			try await austrian.withScope {
				await Task.yield()
				throw Failure()
			}
		}
	}

	// MARK: Child tasks

	@Test("async let inherits the scope")
	func asyncLet() async {
		await austrian.withScope {
			async let scoped = Locale.scoped
			#expect(await scoped == austrian)
		}
	}

	@Test("Task groups inherit the scope")
	func taskGroup() async {
		let locales = await austrian.withScope {
			await withTaskGroup(of: Locale.self) { group in
				for _ in 0..<4 {
					group.addTask { Locale.scoped }
				}

				var locales: [Locale] = []
				for await locale in group {
					locales.append(locale)
				}
				return locales
			}
		}

		#expect(locales == Array(repeating: austrian, count: 4))
	}

	@Test("Unstructured tasks inherit the scope")
	func unstructured() async {
		let scoped = await austrian.withScope {
			await Task { Locale.scoped }.value
		}

		#expect(scoped == austrian)
	}

	@Test("Detached tasks don't inherit the scope")
	func detached() async {
		await #expect(processExitsWith: .failure) {
			await Locale(identifier: "de-AT").withScope {
				await Task.detached { _ = Locale.scoped }.value
			}
		}
	}

	@Test("Parallel scopes stay separate")
	func parallel() async {
		let locales = ["de-AT", "en-AU", "ja-JP", "pt-BR"].map(Locale.init(identifier:))

		let scoped = await withTaskGroup(of: (Locale, Locale).self) { group in
			for locale in locales {
				group.addTask {
					await locale.withScope {
						await Task.yield()
						return (locale, Locale.scoped)
					}
				}
			}

			var pairs: [(Locale, Locale)] = []
			for await pair in group {
				pairs.append(pair)
			}
			return pairs
		}

		#expect(scoped.count == locales.count)
		#expect(scoped.allSatisfy { $0.0 == $0.1 })
	}

	// MARK: Isolation

	@Test("The asynchronous scope runs on the caller's actor")
	func isolation() async {
		let studio = Studio()

		#expect(await studio.book(in: austrian) == austrian)
		#expect(await studio.bookings == 1)
	}
}

// MARK: - Support

/// An actor whose state is mutated inside a scope. Compiles only if the closure stays on the
/// actor, which `nonisolated(nonsending)` guarantees.
private actor Studio {
	var bookings = 0

	func book(in locale: Locale) async -> Locale {
		await locale.withScope {
			await Task.yield()
			bookings += 1
			return Locale.scoped
		}
	}
}
