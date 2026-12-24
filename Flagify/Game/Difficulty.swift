import Foundation

/// Global difficulty shared by the tap quiz, the voice quiz and the map quiz.
enum Difficulty: String, CaseIterable, Identifiable {
    case easy = "Easy"
    case normal = "Normal"
    case hard = "Hard"

    var id: String { rawValue }

    var caption: String {
        switch self {
        case .easy: "Well-known countries"
        case .normal: "Every country — already tough"
        case .hard: "Weighted toward obscure flags"
        }
    }

    /// What the difficulty means in Map mode.
    var mapCaption: String {
        switch self {
        case .easy: "The easier countries to spot"
        case .normal: "Every country on the continent"
        case .hard: "Every country, and you type the name"
        }
    }
}

extension Country {
    /// The countries available to draw from at a given difficulty.
    static func pool(for difficulty: Difficulty) -> [Country] {
        switch difficulty {
        case .easy: all.filter { easyCodes.contains($0.code) }
        case .normal, .hard: all
        }
    }

    /// Selection weight. Hard mode favors obscure flags; other modes are uniform.
    static func weight(for country: Country, difficulty: Difficulty) -> Double {
        guard difficulty == .hard else { return 1 }
        if easyCodes.contains(country.code) { return 1 }
        if obscureCodes.contains(country.code) { return 9 }
        return 3
    }

    /// ~54 widely recognized countries — the Easy pool.
    static let easyCodes: Set<String> = [
        "us", "ca", "mx", "br", "ar", "cl", "co", "pe", "cu", "jm",
        "gb", "fr", "de", "it", "es", "pt", "nl", "be", "ch", "at", "se", "no", "dk", "fi", "ie", "gr", "pl", "ua", "ru",
        "cn", "jp", "kr", "in", "id", "th", "vn", "ph", "my", "sg", "pk", "bd", "sa", "ae", "il", "ir", "iq", "tr",
        "au", "nz", "za", "eg", "ng", "ke", "ma"
    ]

    /// Genuinely obscure countries that Hard mode leans on.
    static let obscureCodes: Set<String> = [
        // Pacific
        "ki", "nr", "tv", "to", "ws", "vu", "sb", "fm", "mh", "pw", "fj",
        // Caribbean & small Americas
        "dm", "kn", "lc", "vc", "ag", "bb", "gd", "bz", "sr", "gy",
        // Africa
        "bj", "bf", "bi", "cf", "td", "km", "cg", "dj", "gq", "er", "sz", "ga",
        "gm", "gn", "gw", "ls", "lr", "mw", "ml", "mr", "ne", "st", "sl", "ss", "tg",
        // Central Asia & Caucasus
        "kg", "tj", "tm", "am", "az",
        // Europe micro / Balkans
        "li", "sm", "mc", "ad", "mk", "xk", "me", "md",
        // Asia small
        "bt", "mv", "bn", "tl"
    ]
}
