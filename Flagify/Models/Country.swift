import Foundation

/// A country with its flag emoji and an approximate map location (centroid).
struct Country: Identifiable, Equatable, Hashable {
    var id: String { name }
    let name: String
    let flag: String          // emoji, used on the answer buttons
    let code: String          // ISO 3166-1 alpha-2, also the flag image asset name
    let latitude: Double
    let longitude: Double
}

extension Country {
    /// The pool of countries the quiz draws from.
    /// Coordinates are rough centroids — good enough to place the country on a world map.
    /// Each `code` matches a bundled flag image in Assets.xcassets/Flags.
    static let all: [Country] = [
        Country(name: "Argentina", flag: "🇦🇷", code: "ar", latitude: -38.42, longitude: -63.62),
        Country(name: "Australia", flag: "🇦🇺", code: "au", latitude: -25.27, longitude: 133.78),
        Country(name: "Austria", flag: "🇦🇹", code: "at", latitude: 47.52, longitude: 14.55),
        Country(name: "Belgium", flag: "🇧🇪", code: "be", latitude: 50.50, longitude: 4.47),
        Country(name: "Brazil", flag: "🇧🇷", code: "br", latitude: -14.24, longitude: -51.93),
        Country(name: "Canada", flag: "🇨🇦", code: "ca", latitude: 56.13, longitude: -106.35),
        Country(name: "Chile", flag: "🇨🇱", code: "cl", latitude: -35.68, longitude: -71.54),
        Country(name: "China", flag: "🇨🇳", code: "cn", latitude: 35.86, longitude: 104.20),
        Country(name: "Colombia", flag: "🇨🇴", code: "co", latitude: 4.57, longitude: -74.30),
        Country(name: "Croatia", flag: "🇭🇷", code: "hr", latitude: 45.10, longitude: 15.20),
        Country(name: "Czechia", flag: "🇨🇿", code: "cz", latitude: 49.82, longitude: 15.47),
        Country(name: "Denmark", flag: "🇩🇰", code: "dk", latitude: 56.26, longitude: 9.50),
        Country(name: "Egypt", flag: "🇪🇬", code: "eg", latitude: 26.82, longitude: 30.80),
        Country(name: "Finland", flag: "🇫🇮", code: "fi", latitude: 61.92, longitude: 25.75),
        Country(name: "France", flag: "🇫🇷", code: "fr", latitude: 46.23, longitude: 2.21),
        Country(name: "Germany", flag: "🇩🇪", code: "de", latitude: 51.17, longitude: 10.45),
        Country(name: "Greece", flag: "🇬🇷", code: "gr", latitude: 39.07, longitude: 21.82),
        Country(name: "Hungary", flag: "🇭🇺", code: "hu", latitude: 47.16, longitude: 19.50),
        Country(name: "Iceland", flag: "🇮🇸", code: "is", latitude: 64.96, longitude: -19.02),
        Country(name: "India", flag: "🇮🇳", code: "in", latitude: 20.59, longitude: 78.96),
        Country(name: "Indonesia", flag: "🇮🇩", code: "id", latitude: -0.79, longitude: 113.92),
        Country(name: "Iran", flag: "🇮🇷", code: "ir", latitude: 32.43, longitude: 53.69),
        Country(name: "Iraq", flag: "🇮🇶", code: "iq", latitude: 33.22, longitude: 43.68),
        Country(name: "Ireland", flag: "🇮🇪", code: "ie", latitude: 53.41, longitude: -8.24),
        Country(name: "Israel", flag: "🇮🇱", code: "il", latitude: 31.05, longitude: 34.85),
        Country(name: "Italy", flag: "🇮🇹", code: "it", latitude: 41.87, longitude: 12.57),
        Country(name: "Japan", flag: "🇯🇵", code: "jp", latitude: 36.20, longitude: 138.25),
        Country(name: "Kenya", flag: "🇰🇪", code: "ke", latitude: -0.02, longitude: 37.91),
        Country(name: "Malaysia", flag: "🇲🇾", code: "my", latitude: 4.21, longitude: 101.98),
        Country(name: "Mexico", flag: "🇲🇽", code: "mx", latitude: 23.63, longitude: -102.55),
        Country(name: "Morocco", flag: "🇲🇦", code: "ma", latitude: 31.79, longitude: -7.09),
        Country(name: "Nepal", flag: "🇳🇵", code: "np", latitude: 28.39, longitude: 84.12),
        Country(name: "Netherlands", flag: "🇳🇱", code: "nl", latitude: 52.13, longitude: 5.29),
        Country(name: "New Zealand", flag: "🇳🇿", code: "nz", latitude: -40.90, longitude: 174.89),
        Country(name: "Nigeria", flag: "🇳🇬", code: "ng", latitude: 9.08, longitude: 8.68),
        Country(name: "Norway", flag: "🇳🇴", code: "no", latitude: 60.47, longitude: 8.47),
        Country(name: "Pakistan", flag: "🇵🇰", code: "pk", latitude: 30.38, longitude: 69.35),
        Country(name: "Peru", flag: "🇵🇪", code: "pe", latitude: -9.19, longitude: -75.02),
        Country(name: "Philippines", flag: "🇵🇭", code: "ph", latitude: 12.88, longitude: 121.77),
        Country(name: "Poland", flag: "🇵🇱", code: "pl", latitude: 51.92, longitude: 19.15),
        Country(name: "Portugal", flag: "🇵🇹", code: "pt", latitude: 39.40, longitude: -8.22),
        Country(name: "Romania", flag: "🇷🇴", code: "ro", latitude: 45.94, longitude: 24.97),
        Country(name: "Russia", flag: "🇷🇺", code: "ru", latitude: 61.52, longitude: 105.32),
        Country(name: "Saudi Arabia", flag: "🇸🇦", code: "sa", latitude: 23.89, longitude: 45.08),
        Country(name: "Singapore", flag: "🇸🇬", code: "sg", latitude: 1.35, longitude: 103.82),
        Country(name: "South Africa", flag: "🇿🇦", code: "za", latitude: -30.56, longitude: 22.94),
        Country(name: "South Korea", flag: "🇰🇷", code: "kr", latitude: 35.91, longitude: 127.77),
        Country(name: "Spain", flag: "🇪🇸", code: "es", latitude: 40.46, longitude: -3.75),
        Country(name: "Sweden", flag: "🇸🇪", code: "se", latitude: 60.13, longitude: 18.64),
        Country(name: "Switzerland", flag: "🇨🇭", code: "ch", latitude: 46.82, longitude: 8.23),
        Country(name: "Thailand", flag: "🇹🇭", code: "th", latitude: 15.87, longitude: 100.99),
        Country(name: "Turkey", flag: "🇹🇷", code: "tr", latitude: 38.96, longitude: 35.24),
        Country(name: "Ukraine", flag: "🇺🇦", code: "ua", latitude: 48.38, longitude: 31.17),
        Country(name: "United Arab Emirates", flag: "🇦🇪", code: "ae", latitude: 23.42, longitude: 53.85),
        Country(name: "United Kingdom", flag: "🇬🇧", code: "gb", latitude: 55.38, longitude: -3.44),
        Country(name: "United States", flag: "🇺🇸", code: "us", latitude: 37.09, longitude: -95.71),
        Country(name: "Vietnam", flag: "🇻🇳", code: "vn", latitude: 14.06, longitude: 108.28),
        Country(name: "Kazakhstan", flag: "🇰🇿", code: "kz", latitude: 48.02, longitude: 66.92),
        Country(name: "Bangladesh", flag: "🇧🇩", code: "bd", latitude: 23.68, longitude: 90.36),
        Country(name: "Cuba", flag: "🇨🇺", code: "cu", latitude: 21.52, longitude: -77.78),
        Country(name: "Ethiopia", flag: "🇪🇹", code: "et", latitude: 9.15, longitude: 40.49),
        Country(name: "Ghana", flag: "🇬🇭", code: "gh", latitude: 7.95, longitude: -1.02),
        Country(name: "Jamaica", flag: "🇯🇲", code: "jm", latitude: 18.11, longitude: -77.30),
        Country(name: "Jordan", flag: "🇯🇴", code: "jo", latitude: 30.59, longitude: 36.24),
        Country(name: "Kuwait", flag: "🇰🇼", code: "kw", latitude: 29.31, longitude: 47.48),
        Country(name: "Lebanon", flag: "🇱🇧", code: "lb", latitude: 33.85, longitude: 35.86),
        Country(name: "Mongolia", flag: "🇲🇳", code: "mn", latitude: 46.86, longitude: 103.85),
        Country(name: "Qatar", flag: "🇶🇦", code: "qa", latitude: 25.35, longitude: 51.18),
        Country(name: "Sri Lanka", flag: "🇱🇰", code: "lk", latitude: 7.87, longitude: 80.77),
        Country(name: "Venezuela", flag: "🇻🇪", code: "ve", latitude: 6.42, longitude: -66.59),
        Country(name: "Serbia", flag: "🇷🇸", code: "rs", latitude: 44.02, longitude: 21.01),
        Country(name: "Slovakia", flag: "🇸🇰", code: "sk", latitude: 48.67, longitude: 19.70),
        Country(name: "Bulgaria", flag: "🇧🇬", code: "bg", latitude: 42.73, longitude: 25.49),
        Country(name: "Cambodia", flag: "🇰🇭", code: "kh", latitude: 12.57, longitude: 104.99),
        Country(name: "Tunisia", flag: "🇹🇳", code: "tn", latitude: 33.89, longitude: 9.54),
        Country(name: "Uruguay", flag: "🇺🇾", code: "uy", latitude: -32.52, longitude: -55.77),
        Country(name: "Ecuador", flag: "🇪🇨", code: "ec", latitude: -1.83, longitude: -78.18),
        Country(name: "Bolivia", flag: "🇧🇴", code: "bo", latitude: -16.29, longitude: -63.59),
        Country(name: "Panama", flag: "🇵🇦", code: "pa", latitude: 8.54, longitude: -80.78),
        Country(name: "Costa Rica", flag: "🇨🇷", code: "cr", latitude: 9.75, longitude: -83.75)
    ]
}

// MARK: - Difficulty metadata (used by Hard mode)

extension Country {
    /// How recognizable the flag is (5 = household name, 1 = obscure).
    /// Hard mode biases toward the low-fame flags. Anything unlisted defaults to 3.
    var fame: Int { Self.fameByCode[code] ?? 3 }

    /// A visual-similarity group; flags in the same family are easily confused.
    /// Hard mode draws the wrong answers from the same family when possible.
    var family: String? { Self.familyByCode[code] }

    private static let fameByCode: [String: Int] = [
        // very famous
        "br": 5, "ca": 5, "cn": 5, "fr": 5, "de": 5, "in": 5, "it": 5, "jp": 5,
        "ru": 5, "za": 5, "es": 5, "ch": 5, "gb": 5, "us": 5,
        // well known
        "au": 4, "gr": 4, "ie": 4, "il": 4, "mx": 4, "nl": 4, "nz": 4, "pl": 4,
        "sa": 4, "kr": 4, "se": 4, "tr": 4, "ua": 4, "jm": 4,
        // lesser known
        "cz": 2, "hu": 2, "is": 2, "id": 2, "iq": 2, "my": 2, "ma": 2, "ng": 2,
        "pe": 2, "ph": 2, "ro": 2, "th": 2, "bd": 2, "et": 2, "gh": 2, "lb": 2,
        "lk": 2, "ve": 2, "tn": 2, "uy": 2,
        // obscure
        "kz": 1, "jo": 1, "kw": 1, "mn": 1, "qa": 1, "rs": 1, "sk": 1, "bg": 1,
        "kh": 1, "ec": 1, "bo": 1, "pa": 1, "cr": 1
    ]

    private static let familyByCode: [String: String] = [
        // Nordic crosses
        "dk": "nordic", "fi": "nordic", "is": "nordic", "no": "nordic", "se": "nordic",
        // Gran Colombia (yellow–blue–red horizontal)
        "co": "granColombia", "ec": "granColombia", "ve": "granColombia",
        // Pan-Slavic (white–blue–red)
        "ru": "panSlav", "rs": "panSlav", "sk": "panSlav", "hr": "panSlav",
        // Vertical tricolors
        "fr": "vTricolor", "it": "vTricolor", "ie": "vTricolor", "be": "vTricolor", "ro": "vTricolor",
        // Pan-Arab (red / white / black / green)
        "eg": "arab", "iq": "arab", "jo": "arab", "kw": "arab", "ae": "arab",
        // Red field, white crescent + star
        "tr": "crescentRed", "tn": "crescentRed",
        // Red field with a central symbol
        "cn": "redSymbol", "vn": "redSymbol", "ma": "redSymbol",
        // Red & white bands
        "id": "redWhiteBand", "pl": "redWhiteBand", "sg": "redWhiteBand",
        // Sky-blue & white with a sun
        "ar": "skyBlue", "uy": "skyBlue",
        // Pan-African (red–yellow–green)
        "et": "panAfrican", "gh": "panAfrican", "bo": "panAfrican",
        // Commonwealth blue ensigns (Union Jack canton + stars)
        "au": "ukEnsign", "nz": "ukEnsign"
    ]
}
