# Localized: A string catalog localization library.

### ⚠️ Not intended for general use

This repository is public for convenience, not as a released library.

It exists to serve a small number of my own projects. It has version tags, but no changelog and no stability guarantees. Breaking changes can come with every new minor version, without notice or deprecation.

I'm not accepting issues or pull requests, and I won't be responding to feature requests. This isn't unfriendliness — I just don't have the capacity to support external users, and I'd rather say so plainly than leave anyone guessing.

**Please don't depend on this.**

## If you're using it anyway

Use a tagged version. Never track `main`.

```swift
.package(
    url: "https://github.com/sonaelabs/localized.git",
    .upToNextMinor(from: "0.2.0")
)
```

## Usage

`LocalizedPlugin` generates Swift code for the string catalogs of a target, so that a missing key or a wrong argument is a compile error.

### Setup

Add the plugin to the target, and declare each catalog with `.copy`:

```swift
.executableTarget(
    name: "App",
    dependencies: [
        .product(name: "Localized", package: "localized"),
    ],
    resources: [
        .copy("Resources/Texts.xcstrings"),
    ],
    plugins: [
        .plugin(name: "LocalizedPlugin", package: "localized"),
    ]
)
```

- **Use `.copy` with the path of the file.** With `.process` or no rule, the build compiles the catalog on macOS, and the app stops when it uses the first text. With the path of a folder, the plugin doesn't find the catalogs in it.
- **Use `exclude` for catalogs that aren't ready.** SwiftPM treats every catalog in a target as a resource, so the plugin also generates code for those that aren't declared.
- **Don't name a Swift file of the target like a catalog.** The code for `Texts.xcstrings` is in `Texts.swift`, and a target can't have two files with the same name.

### Example

A catalog `Texts.xcstrings` with these English texts, translated into German:

| Key | Text |
|---|---|
| `login.title` | `Log in` |
| `greeting` | `Hello %(name)@` |
| `rooms` | `%lld room` / `%lld rooms` |

```swift
import Foundation
import Localized

Locale(identifier: "de").withScope {
    String.localized.texts.loginTitle            // "Anmelden"
    String.localized.texts.greeting(name: "Ada") // "Hallo Ada"
    String.localized.texts.rooms(2)              // "2 Räume"
}
```

`withScope` sets the locale once per request or job. Texts read outside of it stop debug builds, and are English in release builds.

If a text isn't translated, readers get the one from the parent language (`es-MX` → `es-419` → `es`), and then the one in the catalog's source language.

### Loading catalogs at the start

A catalog is loaded with its first text. To load it earlier, create a `Table` for it before the app accepts requests. This line is optional:

```swift
_ = Table(name: "Texts", bundle: .module)
```

- If the catalog is missing in the bundle or can't be read, the app stops at the start, and not when it uses the first text.
- The first text is faster, because all catalogs share most of the work.
- Each catalog needs its own line to be checked. The languages don't matter, because a table always loads all of them.
- `.module` has to be the bundle of the target with the catalog.

### Preferred languages

`AcceptLanguageParser` finds the languages an app supports in the `Accept-Language` header of a browser, best one first:

```swift
let parser = AcceptLanguageParser(
    supported: ["en", "de", "ja"].map(Locale.Language.init(identifier:))
)

let locales = parser.locales(from: "fr-FR, de-AT;q=0.8, en;q=0.5") // de-AT, en

try await (locales.first ?? Locale(identifier: "en")).withScope { … }
```

Languages match by the same rules as in a catalog. The region comes from the header, so `de-AT` is German text with Austrian formatting. If nothing matches, the result is empty, and the app chooses the default.

### Names

Names follow the ones Xcode generates. The code is internal to the target.

| In the catalog | In Swift |
|---|---|
| Catalog `Texts`, `my-texts` | `String.localized.texts`, `String.localized.myTexts` |
| Key `login.title`, `login_title`, `Login title` | `loginTitle` |
| Key `URLSession` | `urlsession` |
| Key `%lld items` | `items` |
| `%@`, `%lld` | `_ arg1: String`, `_ arg1: Int` |
| `%(user_name)@`, `%(count)lld` | `userName: String`, `count: Int` |
| `%#@rooms@` | `rooms: Int` |

The comment of a key in the catalog becomes the doc comment of its property or method.

Names aren't checked. The compiler reports two keys with the same name, and names that Swift doesn't allow, such as `class` or `404`.

Only the text in the source language decides which parameters there are. Translations can reorder them (`%2$@`, `%2$(name)@`) or leave them out.

### Warnings

The build shows what's wrong in a catalog, with the line of the key or language:

```
Texts.xcstrings:7: warning: 'greeting' (de): The translation is empty
```

These are the most common ones:

| Warning | Meaning |
|---|---|
| The source text is missing / empty | No code is generated for the key. |
| The translation is missing / empty | Neither the language nor one of its parents has the text. Readers get the source language. |
| The translation is ignored, because the catalog also has pt | The catalog has two spellings of the same language, such as `pt` and `pt-BR`. Readers never see this text. |
| The plural variant 'few' is missing | The language needs this variant. Readers get `other`. |
| The plural variant 'few' is empty | Readers see an empty text. |
| Argument 1 has plural variants in en, but not in de | The translation is a single text for every number, such as `%lld Räume`. Readers can see the wrong form, such as "1 Räume". |
| Argument 2 is skipped, so its type is unknown | The source text uses `%1$@` and `%3$@`, but not argument 2. No code is generated for the key. |
| Argument 1 is a string, but an integer in en | The translation uses a different type than the source text. Debug builds stop when they show it, release builds show a gap or 0. |
| Argument 2 doesn't exist in en | The translation uses an argument that the source text doesn't have. Same consequence. |

- A translation is expected in every language that the catalog contains, except for keys marked "Don't translate".
- If a single text is intended for every number, such as `Räume: %lld`, give the translation plural variants with the same text in each.
- Keys marked "Don't translate" still need a text in the source language.
- Warnings never stop the build. They only appear when a catalog changed or in a clean build, such as on CI.
- On Linux, SwiftPM adds a warning of its own for each catalog, which you can ignore: "no rule to process file … of type 'text.json.xcstrings'".
- Swapped names are an error and stop the build, because readers would see the values in the wrong places. If the source text is `%(guest)@ booked %(room)@`, a translation that starts with the room needs positions: `%2$(room)@: %1$(guest)@`. Names that the source text doesn't have are allowed.
- A catalog that can't be read is an error. That includes placeholders other than `%@`, `%lld`, their named and positional forms, `%#@name@`, `%arg` and `%%`. For example, `%d` isn't supported.

To make sure that a catalog is complete, check it in a test of the app:

```swift
import Localized
import Testing
@testable import App

@Test func textsAreComplete() {
    let problems = Table.problems(in: "Texts", bundle: .module)
    #expect(problems.isEmpty)
}
```

`problems` contains all warnings of the build and swapped names, in the same order, but without file and line. If the German text of `greeting` is empty, it's:

```swift
["'greeting' (de): The translation is empty"]
```

- `.module` has to be the bundle of the target with the catalog. `@testable import` makes it available if the test target has no resources of its own.
- A language that no key of the catalog has isn't a problem. If an app needs certain languages, it has to check that itself.
- A catalog that is missing or can't be read stops the test.

## Plural rules

Localized selects plural variants with CLDR's cardinal plural rules, for integers only. Fractions never select a variant: format them with Foundation and pass them as strings.

| File | Contents |
|---|---|
| `Sources/Localized/Plural.swift` | The rules as closures, and the lookup from a language to its rules |
| `Tests/LocalizedTests/Resources/plurals.json` | CLDR's rules and samples, used by the tests only |
| `Tests/LocalizedTests/Support/CLDR.swift` | Reads `plurals.json` and its `@integer` samples |
| `Tests/LocalizedTests/PluralTests.swift` | Checks every rule against CLDR |

The current data is CLDR 49 (cldr-json tag `49.0.0`).

### How the rules are organized

- **One closure per category.** A `Plural` holds the rules of a language: for each category except `other`, whether an integer belongs to it. At most one of them holds for an integer; if none does, it's `other`.
- **Shared rules.** Languages that select the same category for every integer share one `Plural`, even where CLDR writes the conditions differently (they often differ only for decimals).
- **Names** describe what the members share: the categories when that's unambiguous (`onlyOther`, `oneOther`, `oneTwoOther`), a language family (`eastSlavic`, `serboCroatian`, `romanceOne`), or a representative language (`hindi`, `polish`).
- **`languages`** maps every CLDR language code to its rules, in the order of `plurals.json`.
- **`exceptions`** holds locales whose rules differ from their language's. Currently only `pt-PT`. CLDR's plural-specific parent locales are empty, so other regions use their language's rules (`pt-AO` → `pt`). A table applies the rules of the catalog language it picked, so `pt-AO` reading `pt-PT` text uses `pt-PT`'s rules.
- **`Plural(language:)`** returns `nil` for languages CLDR has no rules for. The caller decides the fallback; selecting `.other` matches ICU and Apple's behaviour.

### Updating CLDR

1. Download `plurals.json` for the new release:

   ```sh
   curl -o Tests/LocalizedTests/Resources/plurals.json \
     https://raw.githubusercontent.com/unicode-org/cldr-json/<tag>/cldr-json/cldr-core/supplemental/plurals.json
   ```

2. Update the version in three places: the `version` test in `PluralTests.swift`, the comment above the rules in `Plural.swift`, and this README.
3. Check `cldr-core/supplemental/parentLocales.json` of the same release: if its `plurals` block is no longer empty, the listed locales need entries in `exceptions`.
4. Run the tests. `PluralTests` reports what changed:
   - **A sample selects the wrong category:** a rule changed. Fix the closure, or split the group if only some of its locales changed.
   - **A locale has no rules:** CLDR added a language. Add it to `languages`, with existing rules or new ones.
   - **`available` fails while `samples` passes:** the lookup, not a rule, disagrees with CLDR for one of Foundation's identifiers.
5. Update `NOTICE.md` if the license text or the source changed.
6. Commit the data and the code together, with the CLDR version in the message. The diff of `plurals.json` shows what CLDR changed, and the diff of `Plural.swift` shows the response.

If a supported language gains or loses a category, check the plural variants in the apps' string catalogs.

## Third-party notices

Localized includes data from the Unicode CLDR project. See [NOTICE.md](NOTICE.md) for sources and license terms.

## License

[MIT](LICENSE.md) — you're free to use, copy, and modify this.
The license grants you rights; it doesn't come with support.
