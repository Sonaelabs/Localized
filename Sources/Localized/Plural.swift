//
// Copyright © 2026 Sonae Labs.
// Released under the MIT License.
//

#if canImport(FoundationEssentials)
import FoundationEssentials
import FoundationInternationalization
#else
import Foundation
#endif

/// A CLDR plural category.
package enum Plural: String, CaseIterable, Decodable, CodingKeyRepresentable, Sendable {

	case zero
	case one
	case two
	case few
	case many
	case other

	/// Selects the plural category for an integer.
	struct Rule: Sendable {

		private let select: @Sendable (Int) -> Plural

		private init(_ select: @escaping @Sendable (Int) -> Plural) {
			self.select = select
		}

		/// CLDR rules use the absolute value: -1 selects like 1.
		func category(for count: Int) -> Plural {
			let magnitude = Int(clamping: count.magnitude)
			return select(magnitude)
		}
	}
}

// MARK: -

extension Plural.Rule {

	/// Returns a language's plural rule.
	static func rule(for language: Locale.Language) -> Self? {
		Self.exceptions[language] ?? language.languageCode.flatMap { Self.rules[$0] }
	}
}

// MARK: - Rules

// Cardinal plural rules from CLDR 49, for integers only.
// Locales whose rules select the same category for every integer share one rule;
// each is named after a representative language. Checked against plurals.json by PluralTests.

extension Plural.Rule {

	/// bm, bo, dz, hnj, id, ig, ii, ja, jbo, jv, jw, kde, kea, km, ko, lkt, lo, ms, my, nqo, osa, sah, ses, sg, su,
	/// th, to, tpi, und, wo, yo, yue, zh
	private static let onlyOther = Self { _ in .other }

	/// af, an, asa, ast, az, bal, bem, bez, bg, brx, ce, cgg, chr, ckb, da, de, dv, ee, el, en, eo, et, eu, fi, fo,
	/// fur, fy, gsw, ha, haw, hu, ia, ie, io, jgo, jmc, ka, kaj, kcg, kk, kkj, kl, ks, ksb, ku, ky, lb, lg, lij, mas,
	/// mgo, ml, mn, mr, nah, nb, nd, ne, nl, nn, nnh, no, nr, ny, nyn, om, or, os, pap, ps, rm, rof, rwk, saq, sc, sd,
	/// sdh, seh, sn, so, sq, ss, ssy, st, sv, sw, syr, ta, te, teo, tig, tk, tn, tr, ts, ug, ur, uz, ve, vo, vun, wae,
	/// xh, xog, yi
	private static let oneOther = Self { $0 == 1 ? .one : .other }

	/// ar, ars
	private static let arabic = Self { n in
		if n == 0 { return .zero }
		if n == 1 { return .one }
		if n == 2 { return .two }
		if (3...10).contains(n % 100) { return .few }
		if (11...99).contains(n % 100) { return .many }
		return .other
	}

	/// br
	private static let breton = Self { n in
		if n % 10 == 1 && ![11, 71, 91].contains(n % 100) { return .one }
		if n % 10 == 2 && ![12, 72, 92].contains(n % 100) { return .two }
		if (n % 10 == 9 || (3...4).contains(n % 10)) && !((10...19).contains(n % 100) || (70...79).contains(n % 100) || (90...99).contains(n % 100)) { return .few }
		if n != 0 && n % 1_000_000 == 0 { return .many }
		return .other
	}

	/// blo, cv, ksh, lag
	private static let colognian = Self { n in
		if n == 0 { return .zero }
		if n == 1 { return .one }
		return .other
	}

	/// kw
	private static let cornish = Self { n in
		if n == 0 { return .zero }
		if n == 1 { return .one }
		if [2, 22, 42, 62, 82].contains(n % 100) || (n % 1000 == 0 && ([40_000, 60_000, 80_000].contains(n % 100_000) || (1000...20_000).contains(n % 100_000))) || (n != 0 && n % 1_000_000 == 100_000) { return .two }
		if [3, 23, 43, 63, 83].contains(n % 100) { return .few }
		if n != 1 && [1, 21, 41, 61, 81].contains(n % 100) { return .many }
		return .other
	}

	/// cs, sk
	private static let czechSlovak = Self { n in
		if n == 1 { return .one }
		if (2...4).contains(n) { return .few }
		return .other
	}

	/// ceb, fil, tl
	private static let filipino = Self { n in
		if (1...3).contains(n) || ![4, 6, 9].contains(n % 10) { return .one }
		return .other
	}

	/// fr, pt
	private static let romanceZeroOne = Self { n in
		if (0...1).contains(n) { return .one }
		if n != 0 && n % 1_000_000 == 0 { return .many }
		return .other
	}

	/// he, iu, naq, sat, se, sma, smi, smj, smn, sms
	private static let oneTwoOther = Self { n in
		if n == 1 { return .one }
		if n == 2 { return .two }
		return .other
	}

	/// ak, am, as, bho, bn, csw, doi, fa, ff, gu, guw, hi, hy, kab, kn, kok, kok-Latn, ln, mg, nso, pa, pcm, si, tg,
	/// ti, vi, wa, zu
	private static let hindi = Self { n in
		if (0...1).contains(n) { return .one }
		return .other
	}

	/// is, mk
	private static let icelandic = Self { n in
		if n % 10 == 1 && n % 100 != 11 { return .one }
		return .other
	}

	/// ga
	private static let irish = Self { n in
		if n == 1 { return .one }
		if n == 2 { return .two }
		if (3...6).contains(n) { return .few }
		if (7...10).contains(n) { return .many }
		return .other
	}

	/// lv, prg
	private static let latvian = Self { n in
		if n % 10 == 0 || (11...19).contains(n % 100) { return .zero }
		if n % 10 == 1 && n % 100 != 11 { return .one }
		return .other
	}

	/// lt
	private static let lithuanian = Self { n in
		if n % 10 == 1 && !(11...19).contains(n % 100) { return .one }
		if (2...9).contains(n % 10) && !(11...19).contains(n % 100) { return .few }
		return .other
	}

	/// mt
	private static let maltese = Self { n in
		if n == 1 { return .one }
		if n == 2 { return .two }
		if n == 0 || (3...10).contains(n % 100) { return .few }
		if (11...19).contains(n % 100) { return .many }
		return .other
	}

	/// gv
	private static let manx = Self { n in
		if n % 10 == 1 { return .one }
		if n % 10 == 2 { return .two }
		if [0, 20, 40, 60, 80].contains(n % 100) { return .few }
		return .other
	}

	/// pl
	private static let polish = Self { n in
		if n == 1 { return .one }
		if (2...4).contains(n % 10) && !(12...14).contains(n % 100) { return .few }
		if (n != 1 && (0...1).contains(n % 10)) || (5...9).contains(n % 10) || (12...14).contains(n % 100) { return .many }
		return .other
	}

	/// mo, ro
	private static let romanian = Self { n in
		if n == 1 { return .one }
		if n == 0 || (n != 1 && (1...19).contains(n % 100)) { return .few }
		return .other
	}

	/// be, ru, uk
	private static let eastSlavic = Self { n in
		if n % 10 == 1 && n % 100 != 11 { return .one }
		if (2...4).contains(n % 10) && !(12...14).contains(n % 100) { return .few }
		if n % 10 == 0 || (5...9).contains(n % 10) || (11...14).contains(n % 100) { return .many }
		return .other
	}

	/// sgs
	private static let samogitian = Self { n in
		if n % 10 == 1 && n % 100 != 11 { return .one }
		if n == 2 { return .two }
		if n != 2 && (2...9).contains(n % 10) && !(11...19).contains(n % 100) { return .few }
		return .other
	}

	/// gd
	private static let scottishGaelic = Self { n in
		if [1, 11].contains(n) { return .one }
		if [2, 12].contains(n) { return .two }
		if (3...10).contains(n) || (13...19).contains(n) { return .few }
		return .other
	}

	/// bs, hr, sh, sr
	private static let serboCroatian = Self { n in
		if n % 10 == 1 && n % 100 != 11 { return .one }
		if (2...4).contains(n % 10) && !(12...14).contains(n % 100) { return .few }
		return .other
	}

	/// dsb, hsb, sl
	private static let slovenian = Self { n in
		if n % 100 == 1 { return .one }
		if n % 100 == 2 { return .two }
		if (3...4).contains(n % 100) { return .few }
		return .other
	}

	/// ca, es, gl, it, lld, pt-PT, scn, vec
	private static let romanceOne = Self { n in
		if n == 1 { return .one }
		if n != 0 && n % 1_000_000 == 0 { return .many }
		return .other
	}

	/// shi
	private static let tachelhit = Self { n in
		if n == 0 || n == 1 { return .one }
		if (2...10).contains(n) { return .few }
		return .other
	}

	/// tzm
	private static let tamazight = Self { n in
		if (0...1).contains(n) || (11...99).contains(n) { return .one }
		return .other
	}

	/// cy
	private static let welsh = Self { n in
		if n == 0 { return .zero }
		if n == 1 { return .one }
		if n == 2 { return .two }
		if n == 3 { return .few }
		if n == 6 { return .many }
		return .other
	}
}

// MARK: - Lookup

extension Plural.Rule {

	/// Locales whose rule differs from their language's.
	private static let exceptions: [Locale.Language: Plural.Rule] = [
		.init(identifier: "pt-PT"): .romanceOne,
	]

	/// One rule per CLDR language code.
	private static let rules: [Locale.LanguageCode: Plural.Rule] = [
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
