//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

@testable import LocalizedGenerator
import Testing

/// The expected names are the ones Xcode generates, unless noted otherwise.
struct CamelCasedTests {

	@Test("Keys become camel case", arguments: [
		("login.title", "loginTitle"),
		("snake_case_key", "snakeCaseKey"),
		("kebab-case", "kebabCase"),
		("SCREAMING_CASE", "screamingCase"),
		("Title", "title"),
		("userID", "userID"),
		("iOS", "iOS"),
		("  spaced  ", "spaced"),
		("title_", "title"),
		("dot..dot", "dotDot"),
		("a/b\\c", "aBC"),
		("Hello, World! It's me", "helloWorldItsMe"),
	])
	func camelCase(key: String, name: String) {
		#expect(key.camelCased == name)
	}

	@Test("Words that start with two uppercase letters are acronyms", arguments: [
		("URLSession", "urlsession"),
		("api-key.HTMLTitle", "apiKeyHtmltitle"),
		("myURLKey", "myURLKey"),
		("OAuth2Token", "oauth2Token"),
		("error.HTTP404NotFound", "errorHttp404NotFound"),
		("A", "a"),
	])
	func acronyms(key: String, name: String) {
		#expect(key.camelCased == name)
	}

	@Test("Digits are words", arguments: [
		("v2.0", "v20"),
		("l10n", "l10N"),
		("model.3D", "model3D"),
	])
	func digits(key: String, name: String) {
		#expect(key.camelCased == name)
	}

	@Test("A leading underscore stays", arguments: [
		("_private", "_Private"),
		("__x", "_X"),
		("_404.title", "_404Title"),
	])
	func underscore(key: String, name: String) {
		#expect(key.camelCased == name)
	}

	@Test("Placeholders aren't part of the name", arguments: [
		("%lld items", "items"),
		("%@ has %lld rooms", "hasRooms"),
		("%1$@ x", "x"),
		("%(user)@ y", "y"),
		("%#@rooms@ for %@", "for"),
		("100 %% sure", "100Sure"),
		("100%", "100"),
	])
	func placeholders(key: String, name: String) {
		#expect(key.camelCased == name)
	}

	@Test("Placeholders before a zero-width non-joiner aren't part of the name", arguments: [
		"%@",
		"%lld",
		"%1$@",
		"%(name)@",
		"%#@name@",
		"%%",
	])
	func joiner(placeholder: String) {
		#expect("list \(placeholder)\u{200C}ها".camelCased == "listها")
	}

	@Test("Substitution names can contain combining marks and joiners", arguments: [
		"%#@gro\u{308}ße@",
		"%#@می\u{200C}خواهم@",
		"%#@क्\u{200D}ष@",
	])
	func substitutionName(placeholder: String) {
		#expect("\(placeholder) rooms".camelCased == "rooms")
	}

	@Test("Other scripts are kept", arguments: [
		("ÜBER.uns", "überUns"),
		("école.Été", "écoleÉté"),
		("日本語.タイトル", "日本語タイトル"),
	])
	func scripts(key: String, name: String) {
		#expect(key.camelCased == name)
	}
}
