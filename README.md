# Localized: A string catalog localization library.

### ⚠️ Not intended for general use

This repository is public for convenience, not as a released library.

It exists to serve a small number of my own projects. It has no versioning, no release process, no changelog, and no stability guarantees. `main` is the only branch, it moves whenever I need something, and breaking changes land without notice or deprecation.

I'm not accepting issues or pull requests, and I won't be responding to feature requests. This isn't unfriendliness — I just don't have the capacity to support external users, and I'd rather say so plainly than leave anyone guessing.

**Please don't depend on this.**

## If you're using it anyway

Pin to an exact revision. Never track `main`.

```swift
.package(
    url: "https://github.com/sonaelabs/localized.git",
    revision: "<commit-sha>"
)
```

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
- **Names** describe what the members share: the categories when that's unambiguous (`onlyOther`, `oneOther`, `oneTwoOther`), a language family (`eastSlavic`, `serboCroatian`, `romanceOne`), or a representative language (`hindi`, `polish`). The doc comment of each lists all its locales.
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

[MIT](LICENSE) — you're free to use, copy, and modify this.
The license grants you rights; it doesn't come with support.
