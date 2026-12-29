import Foundation

/// The rules of the landmarks game: what it asks, what it offers and what it accepts.
enum LandmarkQuestion {
    /// What a round on this continent asks about.
    static func pool(on continent: Continent, difficulty: Difficulty) -> [Landmark] {
        let landmarks = LandmarkMap.all[continent]?.landmarks ?? []
        return difficulty == .easy ? landmarks.filter(\.isFamous) : landmarks
    }

    /// Four landmarks to choose from, all of the same kind: the lit-up one and three from close
    /// by. Where a continent has too few, the rest come from other continents.
    static func makeOptions(for target: Landmark, on continent: Continent) -> [Landmark] {
        let map = LandmarkMap.all[continent]
        guard let home = map?[target]?.spots.first else { return [target] }
        func distance(_ landmark: Landmark) -> CGFloat {
            guard let spot = map?[landmark]?.spots.first else { return .infinity }
            return hypot(spot.x - home.x, spot.y - home.y)
        }
        func isFair(_ landmark: Landmark) -> Bool {
            landmark != target && landmark.kind == target.kind && landmark.id != target.partOf
                && landmark.partOf != target.id
        }
        let here = (map?.landmarks ?? []).filter(isFair).sorted { distance($0) < distance($1) }.prefix(6)
        let elsewhere = Landmark.all.filter { isFair($0) && map?[$0] == nil }.shuffled()
        let wrong = here.shuffled().prefix(3) + elsewhere
        return (wrong.prefix(3) + [target]).shuffled()
    }

    // MARK: - Typing

    /// Whether a typed name means this landmark.
    ///
    /// As strict as `GuessMatcher.matchesTyped`: the text has to fit it better than any other.
    /// Accents, small typos and words like "river" and "mountains" don't matter.
    static func matchesTyped(_ text: String, landmark: Landmark) -> Bool {
        let full = GuessMatcher.normalize(text), short = shortened(full)
        guard short.count >= 2 else { return false }

        let exact = typedForms.filter { $0.names.contains(full) }
        if !exact.isEmpty { return exact.contains { $0.id == landmark.id } }
        let same = typedForms.filter { $0.shortNames.contains(short) }
        if !same.isEmpty { return same.contains { $0.id == landmark.id } }

        // A typo, as long as nothing else is as close.
        let scores = typedForms.map { form in
            (id: form.id, score: form.shortNames.map { GuessMatcher.similarity(short, $0) }.max() ?? 0)
        }
        guard let best = scores.first(where: { $0.id == landmark.id })?.score, best >= 0.75 else { return false }
        return !scores.contains { $0.id != landmark.id && $0.score >= best }
    }

    private static let typedForms = Landmark.all.map { landmark in
        let names = ([landmark.name] + landmark.aliases).map(GuessMatcher.normalize)
        return (id: landmark.id, names: names, shortNames: names.map(shortened))
    }

    /// Without the words that only say what kind of landmark it is.
    private static func shortened(_ name: String) -> String {
        let kinds: Set = ["river", "sea", "ocean", "lake", "desert", "mountain", "mountains", "range", "ranges"]
        let words = name.split(separator: " ").map { $0 == "st" ? "saint" : String($0) }
        let rest = words.filter { !kinds.contains($0) }
        return (rest.isEmpty ? words : rest).joined(separator: " ")
    }
}
