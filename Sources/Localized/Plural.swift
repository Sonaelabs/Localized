//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

import Foundation

struct Plural: ExpressibleByArrayLiteral, Sendable {

	enum Category: String, CaseIterable, Decodable, CodingKeyRepresentable, Sendable {

		case zero
		case one
		case two
		case few
		case many
		case other
	}

	struct Rule: Sendable {

		let category: Category
		let holds: @Sendable (Int) -> Bool
	}

	/// The rule of each category, except for `other`: it's for all integers without a rule.
	let rules: [Rule]

	init(arrayLiteral elements: Rule...) {
		self.rules = elements
	}

	/// The plural rules of `language`, or nil if CLDR has none.
	init?(language: Locale.Language) {
		guard let plural = Self.exceptions[language] ?? language.languageCode.flatMap({ Self.languages[$0] }) else {
			return nil
		}
		self = plural
	}

	/// CLDR rules use the absolute value: -1 selects like 1.
	func category(for count: Int) -> Category {
		let magnitude = Int(clamping: count.magnitude)
		let rule = rules.first { $0.holds(magnitude) }
		return rule?.category ?? .other
	}
}

// MARK: -

extension Plural.Rule {
	fileprivate static func zero(_ holds: @Sendable @escaping (Int) -> Bool) -> Self { .init(category: .zero, holds: holds) }
	fileprivate static func one(_ holds: @Sendable @escaping (Int) -> Bool) -> Self { .init(category: .one, holds: holds) }
	fileprivate static func two(_ holds: @Sendable @escaping (Int) -> Bool) -> Self { .init(category: .two, holds: holds) }
	fileprivate static func few(_ holds: @Sendable @escaping (Int) -> Bool) -> Self { .init(category: .few, holds: holds) }
	fileprivate static func many(_ holds: @Sendable @escaping (Int) -> Bool) -> Self { .init(category: .many, holds: holds) }
}

// MARK: - Rules

// Cardinal plural rules from CLDR 49, for integers only.
// Languages that select the same category for every integer share their rules, named after what they
// have in common or a representative language. Checked against plurals.json by PluralTests.

extension Plural {

	private static let onlyOther: Plural = []

	private static let oneOther: Plural = [
		.one { n in n == 1 }
	]

	private static let arabic: Plural = [
		.zero { n in n == 0 },
		.one  { n in n == 1 },
		.two  { n in n == 2 },
		.few  { n in (3...10).contains(n % 100) },
		.many { n in (11...99).contains(n % 100) },
	]

	private static let breton: Plural = [
		.one  { n in n % 10 == 1 && ![11, 71, 91].contains(n % 100) },
		.two  { n in n % 10 == 2 && ![12, 72, 92].contains(n % 100) },
		.few  { n in (n % 10 == 9 || (3...4).contains(n % 10)) && !((10...19).contains(n % 100) || (70...79).contains(n % 100) || (90...99).contains(n % 100)) },
		.many { n in n != 0 && n % 1_000_000 == 0 },
	]

	private static let colognian: Plural = [
		.zero { n in n == 0 },
		.one  { n in n == 1 },
	]

	private static let cornish: Plural = [
		.zero { n in n == 0 },
		.one  { n in n == 1 },
		.two  { n in [2, 22, 42, 62, 82].contains(n % 100) || (n % 1000 == 0 && ([40_000, 60_000, 80_000].contains(n % 100_000) || (1000...20_000).contains(n % 100_000))) || (n != 0 && n % 1_000_000 == 100_000) },
		.few  { n in [3, 23, 43, 63, 83].contains(n % 100) },
		.many { n in n != 1 && [1, 21, 41, 61, 81].contains(n % 100) },
	]

	private static let czechSlovak: Plural = [
		.one { n in n == 1 },
		.few { n in (2...4).contains(n) },
	]

	private static let filipino: Plural = [
		.one { n in (1...3).contains(n) || ![4, 6, 9].contains(n % 10) },
	]

	private static let romanceZeroOne: Plural = [
		.one  { n in (0...1).contains(n) },
		.many { n in n != 0 && n % 1_000_000 == 0 },
	]

	private static let oneTwoOther: Plural = [
		.one { n in n == 1 },
		.two { n in n == 2 },
	]

	private static let hindi: Plural = [
		.one { n in (0...1).contains(n) },
	]

	private static let icelandic: Plural = [
		.one { n in n % 10 == 1 && n % 100 != 11 },
	]

	private static let irish: Plural = [
		.one  { n in n == 1 },
		.two  { n in n == 2 },
		.few  { n in (3...6).contains(n) },
		.many { n in (7...10).contains(n) },
	]

	private static let latvian: Plural = [
		.zero { n in n % 10 == 0 || (11...19).contains(n % 100) },
		.one  { n in n % 10 == 1 && n % 100 != 11 },
	]

	private static let lithuanian: Plural = [
		.one { n in n % 10 == 1 && !(11...19).contains(n % 100) },
		.few { n in (2...9).contains(n % 10) && !(11...19).contains(n % 100) },
	]

	private static let maltese: Plural = [
		.one  { n in n == 1 },
		.two  { n in n == 2 },
		.few  { n in n == 0 || (3...10).contains(n % 100) },
		.many { n in (11...19).contains(n % 100) },
	]

	private static let manx: Plural = [
		.one { n in n % 10 == 1 },
		.two { n in n % 10 == 2 },
		.few { n in [0, 20, 40, 60, 80].contains(n % 100) },
	]

	private static let polish: Plural = [
		.one  { n in n == 1 },
		.few  { n in (2...4).contains(n % 10) && !(12...14).contains(n % 100) },
		.many { n in (n != 1 && (0...1).contains(n % 10)) || (5...9).contains(n % 10) || (12...14).contains(n % 100) },
	]

	private static let romanian: Plural = [
		.one { n in n == 1 },
		.few { n in n == 0 || (n != 1 && (1...19).contains(n % 100)) },
	]

	private static let eastSlavic: Plural = [
		.one  { n in n % 10 == 1 && n % 100 != 11 },
		.few  { n in (2...4).contains(n % 10) && !(12...14).contains(n % 100) },
		.many { n in n % 10 == 0 || (5...9).contains(n % 10) || (11...14).contains(n % 100) },
	]

	private static let samogitian: Plural = [
		.one { n in n % 10 == 1 && n % 100 != 11 },
		.two { n in n == 2 },
		.few { n in n != 2 && (2...9).contains(n % 10) && !(11...19).contains(n % 100) },
	]

	private static let scottishGaelic: Plural = [
		.one { n in [1, 11].contains(n) },
		.two { n in [2, 12].contains(n) },
		.few { n in (3...10).contains(n) || (13...19).contains(n) },
	]

	private static let serboCroatian: Plural = [
		.one { n in n % 10 == 1 && n % 100 != 11 },
		.few { n in (2...4).contains(n % 10) && !(12...14).contains(n % 100) },
	]

	private static let slovenian: Plural = [
		.one { n in n % 100 == 1 },
		.two { n in n % 100 == 2 },
		.few { n in (3...4).contains(n % 100) },
	]

	private static let romanceOne: Plural = [
		.one  { n in n == 1 },
		.many { n in n != 0 && n % 1_000_000 == 0 },
	]

	private static let tachelhit: Plural = [
		.one { n in n == 0 || n == 1 },
		.few { n in (2...10).contains(n) },
	]

	private static let tamazight: Plural = [
		.one { n in (0...1).contains(n) || (11...99).contains(n) },
	]

	private static let welsh: Plural = [
		.zero { n in n == 0 },
		.one  { n in n == 1 },
		.two  { n in n == 2 },
		.few  { n in n == 3 },
		.many { n in n == 6 },
	]
}

// MARK: - Lookup

extension Plural {

	/// Locales whose rules differ from their language's. `pt-PT` is the only one, because CLDR's
	/// plural-specific parent locales are empty.
	///
	/// Other regions use the rules of their language, such as `pt-AO` those of pt. But if `pt-AO` reads
	/// pt-PT text, it uses the rules of pt-PT.
	private static let exceptions: [Locale.Language: Plural] = [
		.init(identifier: "pt-PT"): .romanceOne,
	]

	private static let languages: [Locale.LanguageCode: Plural] = [
		"af": .oneOther,
		"ak": .hindi,
		"am": .hindi,
		"an": .oneOther,
		"ar": .arabic,
		"ars": .arabic,
		"as": .hindi,
		"asa": .oneOther,
		"ast": .oneOther,
		"az": .oneOther,
		"bal": .oneOther,
		"be": .eastSlavic,
		"bem": .oneOther,
		"bez": .oneOther,
		"bg": .oneOther,
		"bho": .hindi,
		"blo": .colognian,
		"bm": .onlyOther,
		"bn": .hindi,
		"bo": .onlyOther,
		"br": .breton,
		"brx": .oneOther,
		"bs": .serboCroatian,
		"ca": .romanceOne,
		"ce": .oneOther,
		"ceb": .filipino,
		"cgg": .oneOther,
		"chr": .oneOther,
		"ckb": .oneOther,
		"cs": .czechSlovak,
		"csw": .hindi,
		"cv": .colognian,
		"cy": .welsh,
		"da": .oneOther,
		"de": .oneOther,
		"doi": .hindi,
		"dsb": .slovenian,
		"dv": .oneOther,
		"dz": .onlyOther,
		"ee": .oneOther,
		"el": .oneOther,
		"en": .oneOther,
		"eo": .oneOther,
		"es": .romanceOne,
		"et": .oneOther,
		"eu": .oneOther,
		"fa": .hindi,
		"ff": .hindi,
		"fi": .oneOther,
		"fil": .filipino,
		"fo": .oneOther,
		"fr": .romanceZeroOne,
		"fur": .oneOther,
		"fy": .oneOther,
		"ga": .irish,
		"gd": .scottishGaelic,
		"gl": .romanceOne,
		"gsw": .oneOther,
		"gu": .hindi,
		"guw": .hindi,
		"gv": .manx,
		"ha": .oneOther,
		"haw": .oneOther,
		"he": .oneTwoOther,
		"hi": .hindi,
		"hnj": .onlyOther,
		"hr": .serboCroatian,
		"hsb": .slovenian,
		"hu": .oneOther,
		"hy": .hindi,
		"ia": .oneOther,
		"id": .onlyOther,
		"ie": .oneOther,
		"ig": .onlyOther,
		"ii": .onlyOther,
		"io": .oneOther,
		"is": .icelandic,
		"it": .romanceOne,
		"iu": .oneTwoOther,
		"ja": .onlyOther,
		"jbo": .onlyOther,
		"jgo": .oneOther,
		"jmc": .oneOther,
		"jv": .onlyOther,
		"jw": .onlyOther,
		"ka": .oneOther,
		"kab": .hindi,
		"kaj": .oneOther,
		"kcg": .oneOther,
		"kde": .onlyOther,
		"kea": .onlyOther,
		"kk": .oneOther,
		"kkj": .oneOther,
		"kl": .oneOther,
		"km": .onlyOther,
		"kn": .hindi,
		"ko": .onlyOther,
		"kok": .hindi,
		"ks": .oneOther,
		"ksb": .oneOther,
		"ksh": .colognian,
		"ku": .oneOther,
		"kw": .cornish,
		"ky": .oneOther,
		"lag": .colognian,
		"lb": .oneOther,
		"lg": .oneOther,
		"lij": .oneOther,
		"lkt": .onlyOther,
		"lld": .romanceOne,
		"ln": .hindi,
		"lo": .onlyOther,
		"lt": .lithuanian,
		"lv": .latvian,
		"mas": .oneOther,
		"mg": .hindi,
		"mgo": .oneOther,
		"mk": .icelandic,
		"ml": .oneOther,
		"mn": .oneOther,
		"mo": .romanian,
		"mr": .oneOther,
		"ms": .onlyOther,
		"mt": .maltese,
		"my": .onlyOther,
		"nah": .oneOther,
		"naq": .oneTwoOther,
		"nb": .oneOther,
		"nd": .oneOther,
		"ne": .oneOther,
		"nl": .oneOther,
		"nn": .oneOther,
		"nnh": .oneOther,
		"no": .oneOther,
		"nqo": .onlyOther,
		"nr": .oneOther,
		"nso": .hindi,
		"ny": .oneOther,
		"nyn": .oneOther,
		"om": .oneOther,
		"or": .oneOther,
		"os": .oneOther,
		"osa": .onlyOther,
		"pa": .hindi,
		"pap": .oneOther,
		"pcm": .hindi,
		"pl": .polish,
		"prg": .latvian,
		"ps": .oneOther,
		"pt": .romanceZeroOne,
		"rm": .oneOther,
		"ro": .romanian,
		"rof": .oneOther,
		"ru": .eastSlavic,
		"rwk": .oneOther,
		"sah": .onlyOther,
		"saq": .oneOther,
		"sat": .oneTwoOther,
		"sc": .oneOther,
		"scn": .romanceOne,
		"sd": .oneOther,
		"sdh": .oneOther,
		"se": .oneTwoOther,
		"seh": .oneOther,
		"ses": .onlyOther,
		"sg": .onlyOther,
		"sgs": .samogitian,
		"sh": .serboCroatian,
		"shi": .tachelhit,
		"si": .hindi,
		"sk": .czechSlovak,
		"sl": .slovenian,
		"sma": .oneTwoOther,
		"smi": .oneTwoOther,
		"smj": .oneTwoOther,
		"smn": .oneTwoOther,
		"sms": .oneTwoOther,
		"sn": .oneOther,
		"so": .oneOther,
		"sq": .oneOther,
		"sr": .serboCroatian,
		"ss": .oneOther,
		"ssy": .oneOther,
		"st": .oneOther,
		"su": .onlyOther,
		"sv": .oneOther,
		"sw": .oneOther,
		"syr": .oneOther,
		"ta": .oneOther,
		"te": .oneOther,
		"teo": .oneOther,
		"tg": .hindi,
		"th": .onlyOther,
		"ti": .hindi,
		"tig": .oneOther,
		"tk": .oneOther,
		"tl": .filipino,
		"tn": .oneOther,
		"to": .onlyOther,
		"tpi": .onlyOther,
		"tr": .oneOther,
		"ts": .oneOther,
		"tzm": .tamazight,
		"ug": .oneOther,
		"uk": .eastSlavic,
		"und": .onlyOther,
		"ur": .oneOther,
		"uz": .oneOther,
		"ve": .oneOther,
		"vec": .romanceOne,
		"vi": .hindi,
		"vo": .oneOther,
		"vun": .oneOther,
		"wa": .hindi,
		"wae": .oneOther,
		"wo": .onlyOther,
		"xh": .oneOther,
		"xog": .oneOther,
		"yi": .oneOther,
		"yo": .onlyOther,
		"yue": .onlyOther,
		"zh": .onlyOther,
		"zu": .hindi,
	]
}
