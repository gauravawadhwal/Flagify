import Foundation

/// Decides whether a spoken transcript names the target country.
///
/// Layers, cheapest first: normalization → alias/whole-phrase match →
/// edit-distance (fuzzy spelling) → Soundex phonetic key. Any layer matching
/// counts as correct, which makes recognition forgiving of accents and
/// near-miss transcriptions ("Chilly" → Chile, "America" → United States).
enum GuessMatcher {
    static func matches(_ transcript: String, country: Country) -> Bool {
        let said = normalize(transcript)
        guard said.count >= 2 else { return false }
        let saidWords = Set(said.split(separator: " ").map(String.init))

        for form in acceptedForms(for: country) {
            let target = normalize(form)
            if target.isEmpty { continue }

            if said == target { return true }

            if isShort(target) {
                if saidWords.contains(target) { return true }          // whole-word only for "uk", "us"
            } else {
                if (" \(said) ").contains(" \(target) ") { return true } // handles "i think it's france"
                if (" \(target) ").contains(" \(said) ") { return true }
                if similarity(said, target) >= 0.82 { return true }      // fuzzy spelling
                if phoneticKey(said) == phoneticKey(target) { return true }
            }
        }
        return false
    }

    /// Decides whether a typed name means the target country.
    ///
    /// Stricter than `matches`, which has to forgive speech recognition: there, "Niger"
    /// also counts for Nigeria. Here the text has to fit the target better than any other
    /// country or territory. A territory's owner in brackets can be left out. Small typos, aliases and clear short forms ("Bosnia", "St Lucia") are fine.
    static func matchesTyped(_ text: String, country: Country) -> Bool {
        let typed = normalize(String(text.prefix(while: { $0 != "(" })))
            .split(separator: " ")
            .map { $0 == "st" ? "saint" : String($0) }
            .joined(separator: " ")
        guard typed.count >= 2 else { return false }

        // An exact name or alias. "Congo" is an alias of both Congos.
        let exact = typedForms.filter { $0.names.contains(typed) }
        if !exact.isEmpty { return exact.contains { $0.country == country } }

        // The first words of exactly one name.
        if typed.count >= 4 {
            let starts = typedForms.filter { $0.names.contains { $0.hasPrefix(typed + " ") } }
            if !starts.isEmpty { return starts.count == 1 && starts[0].country == country }
        }

        // A typo, as long as nothing else is as close.
        let scores = typedForms.map { form in
            (country: form.country, score: form.names.map { similarity(typed, $0) }.max() ?? 0)
        }
        guard let best = scores.first(where: { $0.country == country })?.score, best >= 0.75 else { return false }
        return !scores.contains { $0.country != country && $0.score >= best }
    }

    private static let typedForms = Country.allPlaces.map {
        (country: $0, names: acceptedForms(for: $0).map(normalize))
    }

    // MARK: - Accepted forms

    private static func acceptedForms(for country: Country) -> [String] {
        [country.name] + (aliases[country.code] ?? [])
    }

    private static let aliases: [String: [String]] = [
        "us": ["usa", "america", "united states of america", "the states"],
        "gb": ["uk", "britain", "great britain", "england", "united kingdom"],
        "ae": ["uae", "emirates", "the emirates"],
        "kr": ["korea", "south korea"],
        "cz": ["czech", "czech republic"],
        "nl": ["holland"],
        "ru": ["russian federation"],
        "cd": ["congo", "democratic republic of the congo", "drc"],
        "cg": ["congo", "congo brazzaville"],
        "ci": ["ivory coast", "cote divoire"],
        "mm": ["burma"],
        "sz": ["swaziland"],
        "cv": ["cabo verde"],
        "tl": ["east timor"],
        "va": ["vatican"],
        "mk": ["macedonia"],
        "kp": ["north korea"],
        "tr": ["turkiye"],
        // Territories. "Virgin Islands" is an alias of both.
        "ac": ["ascension"],
        "bl": ["saint barts"],
        "cc": ["cocos keeling islands", "keeling islands"],
        "fk": ["falklands", "malvinas"],
        "fo": ["faroes", "faeroe islands"],
        "gf": ["guyane"],
        "im": ["mann"],
        "mo": ["macau"],
        "mp": ["northern marianas"],
        "bq-se": ["statia", "saint eustatius"],
        "sx": ["saint maarten"],
        "vg": ["virgin islands", "bvi"],
        "vi": ["virgin islands", "united states virgin islands", "usvi"]
    ]

    // MARK: - Normalization

    private static func normalize(_ s: String) -> String {
        let lowered = s.lowercased()
            .folding(options: .diacriticInsensitive, locale: .current)
            .replacingOccurrences(of: "&", with: " and ")
        let lettersOnly = String(lowered.unicodeScalars.map {
            CharacterSet.letters.contains($0) ? Character($0) : " "
        })
        var text = lettersOnly.split(separator: " ").joined(separator: " ")
        if text.hasPrefix("the ") { text = String(text.dropFirst(4)) }
        return text
    }

    private static func isShort(_ s: String) -> Bool { s.count <= 3 }

    // MARK: - Edit distance

    private static func similarity(_ a: String, _ b: String) -> Double {
        let maxLen = max(a.count, b.count)
        guard maxLen > 0 else { return 1 }
        return 1 - Double(levenshtein(Array(a), Array(b))) / Double(maxLen)
    }

    private static func levenshtein(_ a: [Character], _ b: [Character]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var prev = Array(0...b.count)
        var curr = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            curr[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                curr[j] = Swift.min(prev[j] + 1, curr[j - 1] + 1, prev[j - 1] + cost)
            }
            swap(&prev, &curr)
        }
        return prev[b.count]
    }

    // MARK: - Phonetic (Soundex per word)

    private static func phoneticKey(_ s: String) -> String {
        s.split(separator: " ").map { soundex(String($0)) }.joined(separator: " ")
    }

    private static func soundex(_ word: String) -> String {
        let letters = word.uppercased().unicodeScalars
            .filter { CharacterSet.uppercaseLetters.contains($0) }
            .map { Character($0) }
        guard let first = letters.first else { return "" }

        func code(_ c: Character) -> Character? {
            switch c {
            case "B", "F", "P", "V": return "1"
            case "C", "G", "J", "K", "Q", "S", "X", "Z": return "2"
            case "D", "T": return "3"
            case "L": return "4"
            case "M", "N": return "5"
            case "R": return "6"
            default: return nil   // vowels, H, W, Y
            }
        }

        var result = String(first)
        var lastCode = code(first)
        for c in letters.dropFirst() {
            if let cc = code(c), cc != lastCode { result.append(cc) }
            if c != "H" && c != "W" { lastCode = code(c) }
            if result.count >= 4 { break }
        }
        return String((result + "000").prefix(4))
    }
}
