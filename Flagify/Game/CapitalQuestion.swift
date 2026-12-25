import Foundation

/// The rules of the capitals game: what it asks, what it offers and what it accepts.
enum CapitalQuestion {
    /// The countries among `places` whose capital can be asked. Pass the places that Map
    /// mode has at the chosen difficulty.
    static func pool(from places: [Country]) -> [Country] {
        places.filter { $0.capital?.isAsked == true }
    }

    /// Four cities to choose from: the capital, the city that is easily taken for it if
    /// `includesBigCity`, and capitals of the nearest countries.
    static func makeOptions(for target: Country, pool: [Country], map: ContinentMap,
                            includesBigCity: Bool) -> [String] {
        guard let capital = target.capital, let home = map.shapes[target.code]?.dot else { return [] }
        func distance(_ country: Country) -> CGFloat {
            guard let dot = map.shapes[country.code]?.dot else { return .infinity }
            return hypot(dot.x - home.x, dot.y - home.y)
        }
        let nearby = pool.filter { $0 != target }
            .sorted { distance($0) < distance($1) }
            .prefix(8)
            .compactMap { $0.capital?.name }
        var wrong = nearby.shuffled()
        if includesBigCity, let bigCity = capital.bigCity { wrong.insert(bigCity, at: 0) }
        return (wrong.prefix(3) + [capital.name]).shuffled()
    }

    /// Whether a typed name means the capital of `country`, or another city that is a
    /// capital there in some sense.
    ///
    /// As strict as `GuessMatcher.matchesTyped`: the text has to fit this country better than
    /// any other. Accents, small typos and clear short forms ("Buenos", "St Johns") are fine.
    static func matchesTyped(_ text: String, country: Country) -> Bool {
        let typed = simplified(text)
        guard typed.count >= 3 else { return false }

        let exact = typedForms.filter { $0.names.contains(typed) }
        if !exact.isEmpty { return exact.contains { $0.code == country.code } }

        // "Mexico" doesn't show that you know Mexico City.
        if typed == simplified(country.name) { return false }

        // The first words of exactly one capital's name.
        if typed.count >= 4 {
            let starts = typedForms.filter { $0.names.contains { $0.hasPrefix(typed + " ") } }
            if !starts.isEmpty { return starts.count == 1 && starts[0].code == country.code }
        }

        // A typo, as long as no other capital is as close.
        let scores = typedForms.map { form in
            (code: form.code, score: form.names.map { GuessMatcher.similarity(typed, $0) }.max() ?? 0)
        }
        guard let best = scores.first(where: { $0.code == country.code })?.score, best >= 0.75 else { return false }
        return !scores.contains { $0.code != country.code && $0.score >= best }
    }

    private static let typedForms = Capital.all.filter(\.isAsked).map { capital in
        (code: capital.code, names: ([capital.name] + capital.aliases + capital.others).map(simplified))
    }

    private static func simplified(_ name: String) -> String {
        GuessMatcher.normalize(name)
            .split(separator: " ")
            .map { $0 == "st" ? "saint" : String($0) }
            .joined(separator: " ")
    }
}
