import Foundation

/// What makes a place on the maps a territory rather than a country of its own.
struct Territory: Equatable, Hashable {
    enum Flag: Hashable {
        case own
        /// It has no official flag of its own, so this country's is used.
        case sameAs(String)
        /// Any flag would take a side.
        case notShown
    }

    /// The country it belongs to, or nil if that is disputed.
    let owner: String?
    /// A few words on how it is governed.
    let status: String
    var flag: Flag = .own
}

extension Country {
    var isTerritory: Bool { territory != nil }

    /// The name, followed by the owner in brackets for a territory: "French Guiana (France)".
    var fullName: String {
        guard let territory else { return name }
        // Keeps "(New Zealand)" on one line, also on the map.
        let owner = (territory.owner ?? "disputed").replacingOccurrences(of: " ", with: "\u{00A0}")
        return "\(name) (\(owner))"
    }

    /// The full name with the flag in front, if there is an emoji for it.
    var flagAndName: String { flag.isEmpty ? fullName : "\(flag) \(fullName)" }

    /// The flag's name in Assets.xcassets/Flags.
    var flagImage: String? {
        switch territory?.flag {
        case nil, .own?: code
        case .sameAs(let owner)?: owner
        case .notShown?: nil
        }
    }

    /// Everything on the maps. Flags and Voice ask only about `all`.
    static let allPlaces = all + territories
    static let placeByCode = Dictionary(uniqueKeysWithValues: allPlaces.map { ($0.code, $0) })

    /// Places that aren't countries of their own, but are in Atlas mode: every territory with
    /// an ISO 3166 code where people live permanently. Two codes that cover islands far
    /// apart are split up: Saint Helena, Ascension and Tristan da Cunha, and the Caribbean
    /// Netherlands (Bonaire, Saba and Sint Eustatius). Svalbard stays part of Norway: it is
    /// far off the map of Europe.
    static let territories: [Country] = [
        Country(name: "Åland", flag: "🇦🇽", code: "ax", latitude: 60.2200, longitude: 19.9200,
                territory: Territory(owner: "Finland", status: "Self-governing region of Finland")),
        Country(name: "American Samoa", flag: "🇦🇸", code: "as", latitude: -14.3100, longitude: -170.7200,
                territory: Territory(owner: "US", status: "Territory of the United States")),
        Country(name: "Anguilla", flag: "🇦🇮", code: "ai", latitude: 18.2200, longitude: -63.0600,
                territory: Territory(owner: "UK", status: "British Overseas Territory")),
        Country(name: "Aruba", flag: "🇦🇼", code: "aw", latitude: 12.5200, longitude: -69.9700,
                territory: Territory(owner: "Netherlands", status: "Self-governing, part of the Kingdom of the Netherlands")),
        Country(name: "Ascension Island", flag: "🇦🇨", code: "ac", latitude: -7.9400, longitude: -14.3600,
                territory: Territory(owner: "UK", status: "British Overseas Territory")),
        Country(name: "Bermuda", flag: "🇧🇲", code: "bm", latitude: 32.3100, longitude: -64.7600,
                territory: Territory(owner: "UK", status: "British Overseas Territory")),
        Country(name: "Bonaire", flag: "🇧🇶", code: "bq", latitude: 12.1900, longitude: -68.2900,
                territory: Territory(owner: "Netherlands", status: "Special municipality of the Netherlands")),
        Country(name: "British Virgin Islands", flag: "🇻🇬", code: "vg", latitude: 18.4300, longitude: -64.6200,
                territory: Territory(owner: "UK", status: "British Overseas Territory")),
        Country(name: "Cayman Islands", flag: "🇰🇾", code: "ky", latitude: 19.3200, longitude: -81.2400,
                territory: Territory(owner: "UK", status: "British Overseas Territory")),
        Country(name: "Christmas Island", flag: "🇨🇽", code: "cx", latitude: -10.4900, longitude: 105.6300,
                territory: Territory(owner: "Australia", status: "External territory of Australia")),
        Country(name: "Cocos Islands", flag: "🇨🇨", code: "cc", latitude: -12.1700, longitude: 96.8700,
                territory: Territory(owner: "Australia", status: "External territory of Australia")),
        Country(name: "Cook Islands", flag: "🇨🇰", code: "ck", latitude: -21.2400, longitude: -159.7800,
                territory: Territory(owner: "New Zealand", status: "Self-governing, in free association with New Zealand")),
        Country(name: "Curaçao", flag: "🇨🇼", code: "cw", latitude: 12.1700, longitude: -68.9700,
                territory: Territory(owner: "Netherlands", status: "Self-governing, part of the Kingdom of the Netherlands")),
        Country(name: "Falkland Islands", flag: "🇫🇰", code: "fk", latitude: -51.7500, longitude: -59.1700,
                territory: Territory(owner: "UK", status: "British Overseas Territory, claimed by Argentina")),
        Country(name: "Faroe Islands", flag: "🇫🇴", code: "fo", latitude: 62.0700, longitude: -6.8800,
                territory: Territory(owner: "Denmark", status: "Self-governing, part of the Kingdom of Denmark")),
        Country(name: "French Guiana", flag: "🇫🇷", code: "gf", latitude: 3.9300, longitude: -53.1300,
                territory: Territory(owner: "France", status: "Overseas region of France", flag: .sameAs("fr"))),
        Country(name: "French Polynesia", flag: "🇵🇫", code: "pf", latitude: -17.6500, longitude: -149.4300,
                territory: Territory(owner: "France", status: "Overseas collectivity of France")),
        Country(name: "Gibraltar", flag: "🇬🇮", code: "gi", latitude: 36.1400, longitude: -5.3500,
                territory: Territory(owner: "UK", status: "British Overseas Territory, claimed by Spain")),
        Country(name: "Greenland", flag: "🇬🇱", code: "gl", latitude: 74.3500, longitude: -41.0900,
                territory: Territory(owner: "Denmark", status: "Self-governing, part of the Kingdom of Denmark")),
        Country(name: "Guadeloupe", flag: "🇫🇷", code: "gp", latitude: 16.2500, longitude: -61.5500,
                territory: Territory(owner: "France", status: "Overseas region of France", flag: .sameAs("fr"))),
        Country(name: "Guam", flag: "🇬🇺", code: "gu", latitude: 13.4400, longitude: 144.7900,
                territory: Territory(owner: "US", status: "Territory of the United States")),
        Country(name: "Guernsey", flag: "🇬🇬", code: "gg", latitude: 49.4500, longitude: -2.5800,
                territory: Territory(owner: "UK", status: "British Crown Dependency, not part of the UK")),
        Country(name: "Hong Kong", flag: "🇭🇰", code: "hk", latitude: 22.3500, longitude: 114.1500,
                territory: Territory(owner: "China", status: "Special administrative region of China")),
        Country(name: "Isle of Man", flag: "🇮🇲", code: "im", latitude: 54.2400, longitude: -4.5500,
                territory: Territory(owner: "UK", status: "British Crown Dependency, not part of the UK")),
        Country(name: "Jersey", flag: "🇯🇪", code: "je", latitude: 49.2100, longitude: -2.1300,
                territory: Territory(owner: "UK", status: "British Crown Dependency, not part of the UK")),
        Country(name: "Macao", flag: "🇲🇴", code: "mo", latitude: 22.1600, longitude: 113.5600,
                territory: Territory(owner: "China", status: "Special administrative region of China")),
        Country(name: "Martinique", flag: "🇲🇶", code: "mq", latitude: 14.6400, longitude: -61.0200,
                territory: Territory(owner: "France", status: "Overseas region of France")),
        Country(name: "Mayotte", flag: "🇫🇷", code: "yt", latitude: -12.8300, longitude: 45.1500,
                territory: Territory(owner: "France", status: "Overseas region of France, claimed by the Comoros", flag: .sameAs("fr"))),
        Country(name: "Montserrat", flag: "🇲🇸", code: "ms", latitude: 16.7400, longitude: -62.1900,
                territory: Territory(owner: "UK", status: "British Overseas Territory")),
        Country(name: "New Caledonia", flag: "🇫🇷", code: "nc", latitude: -21.3000, longitude: 165.4900,
                territory: Territory(owner: "France", status: "French territory with a status of its own", flag: .sameAs("fr"))),
        Country(name: "Niue", flag: "🇳🇺", code: "nu", latitude: -19.0500, longitude: -169.8700,
                territory: Territory(owner: "New Zealand", status: "Self-governing, in free association with New Zealand")),
        Country(name: "Norfolk Island", flag: "🇳🇫", code: "nf", latitude: -29.0300, longitude: 167.9500,
                territory: Territory(owner: "Australia", status: "External territory of Australia")),
        Country(name: "Northern Mariana Islands", flag: "🇲🇵", code: "mp", latitude: 15.1900, longitude: 145.7500,
                territory: Territory(owner: "US", status: "Territory of the United States")),
        Country(name: "Pitcairn Islands", flag: "🇵🇳", code: "pn", latitude: -25.0700, longitude: -130.1000,
                territory: Territory(owner: "UK", status: "British Overseas Territory")),
        Country(name: "Puerto Rico", flag: "🇵🇷", code: "pr", latitude: 18.2300, longitude: -66.4700,
                territory: Territory(owner: "US", status: "Territory of the United States")),
        Country(name: "Réunion", flag: "🇫🇷", code: "re", latitude: -21.1200, longitude: 55.5400,
                territory: Territory(owner: "France", status: "Overseas region of France", flag: .sameAs("fr"))),
        Country(name: "Saba", flag: "", code: "bq-sa", latitude: 17.6300, longitude: -63.2400,
                territory: Territory(owner: "Netherlands", status: "Special municipality of the Netherlands")),
        Country(name: "Saint Barthélemy", flag: "🇫🇷", code: "bl", latitude: 17.9000, longitude: -62.8300,
                territory: Territory(owner: "France", status: "Overseas collectivity of France", flag: .sameAs("fr"))),
        Country(name: "Saint Helena", flag: "🇸🇭", code: "sh", latitude: -15.9600, longitude: -5.7100,
                territory: Territory(owner: "UK", status: "British Overseas Territory")),
        Country(name: "Saint Martin", flag: "🇫🇷", code: "mf", latitude: 18.0800, longitude: -63.0600,
                territory: Territory(owner: "France", status: "Overseas collectivity of France, the north of the island", flag: .sameAs("fr"))),
        Country(name: "Saint Pierre and Miquelon", flag: "🇫🇷", code: "pm", latitude: 46.9200, longitude: -56.3000,
                territory: Territory(owner: "France", status: "Overseas collectivity of France", flag: .sameAs("fr"))),
        Country(name: "Sint Eustatius", flag: "", code: "bq-se", latitude: 17.4900, longitude: -62.9700,
                territory: Territory(owner: "Netherlands", status: "Special municipality of the Netherlands")),
        Country(name: "Sint Maarten", flag: "🇸🇽", code: "sx", latitude: 18.0400, longitude: -63.0700,
                territory: Territory(owner: "Netherlands", status: "Self-governing, part of the Kingdom of the Netherlands")),
        Country(name: "Tokelau", flag: "🇹🇰", code: "tk", latitude: -9.1700, longitude: -171.8200,
                territory: Territory(owner: "New Zealand", status: "Territory of New Zealand")),
        Country(name: "Tristan da Cunha", flag: "🇹🇦", code: "ta", latitude: -37.1100, longitude: -12.2800,
                territory: Territory(owner: "UK", status: "British Overseas Territory")),
        Country(name: "Turks and Caicos Islands", flag: "🇹🇨", code: "tc", latitude: 21.8000, longitude: -71.8000,
                territory: Territory(owner: "UK", status: "British Overseas Territory")),
        Country(name: "US Virgin Islands", flag: "🇻🇮", code: "vi", latitude: 17.7300, longitude: -64.7900,
                territory: Territory(owner: "US", status: "Territory of the United States")),
        Country(name: "Wallis and Futuna", flag: "🇫🇷", code: "wf", latitude: -13.2800, longitude: -176.2000,
                territory: Territory(owner: "France", status: "Overseas collectivity of France", flag: .sameAs("fr"))),
        Country(name: "Western Sahara", flag: "", code: "eh", latitude: 24.2200, longitude: -12.8900,
                territory: Territory(owner: nil, status: "Disputed territory, mostly controlled by Morocco", flag: .notShown))
    ]
}
