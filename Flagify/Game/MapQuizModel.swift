import Foundation
import Observation

/// Drives Atlas mode: one country or territory at a time lights up on a continent,
/// and the round ends when every one has been named. Missed ones go to the back of the queue.
@MainActor
@Observable
final class MapQuizModel {
    /// How a country is filled in on the map.
    enum Mark {
        case firstTry
        /// Named correctly after at least one miss.
        case later
        /// Missed, and still waiting to come back.
        case missed
    }

    private(set) var difficulty: Difficulty
    /// Whether this round asks for the places themselves or for their capitals.
    private(set) var subject: MapSubject = .countries
    /// The continent being played, or nil while choosing one.
    private(set) var map: ContinentMap?
    /// The countries and territories in this round.
    private(set) var pool: [Country] = []
    /// Marks keyed by code.
    private(set) var marks: [String: Mark] = [:]
    /// The lit-up place, or nil when no round is running.
    private(set) var target: Country?
    /// The four names to choose from. Empty in Hard, where the name is typed.
    private(set) var options: [Country] = []
    /// The option that was tapped, if any.
    private(set) var selected: Country?
    /// In a round about capitals, the four cities to choose from instead of `options`.
    private(set) var cityOptions: [String] = []
    /// The city that was tapped, if any.
    private(set) var selectedCity: String?
    /// nil until the current question is answered.
    private(set) var wasCorrect: Bool?
    private(set) var questionNumber = 0

    private var queue: [Country] = []

    var hasAnswered: Bool { wasCorrect != nil }
    var isFinished: Bool { map != nil && target == nil }
    var isTyped: Bool { difficulty == .hard }
    /// Whether the well-known city that isn't the capital was picked.
    var pickedBigCity: Bool { selectedCity != nil && selectedCity == target?.capital?.bigCity }
    /// Whether this round asks about territories as well as countries.
    var hasTerritories: Bool { pool.contains(where: \.isTerritory) }
    var filledCount: Int { marks.values.filter { $0 != .missed }.count }
    var firstTryCount: Int { marks.values.filter { $0 == .firstTry }.count }
    /// Places that needed more than one try, for the summary.
    var neededMoreTries: [Country] { pool.filter { marks[$0.code] == .later } }

    init(difficulty: Difficulty = .normal) {
        self.difficulty = difficulty
    }

    // MARK: - Rounds

    func start(_ map: ContinentMap, about subject: MapSubject = .countries) {
        self.map = map
        self.subject = subject
        pool = Self.pool(on: map, about: subject, difficulty: difficulty)
        marks = [:]
        queue = pool.shuffled()
        questionNumber = 0
        next()
    }

    func playAgain() {
        if let map { start(map, about: subject) }
    }

    /// What a round asks about.
    static func pool(on map: ContinentMap, about subject: MapSubject, difficulty: Difficulty) -> [Country] {
        let places = Country.mapPool(from: map.places, difficulty: difficulty)
        return subject == .capitals ? CapitalQuestion.pool(from: places) : places
    }

    /// Back to choosing a continent.
    func leave() {
        map = nil
        pool = []
        marks = [:]
        queue = []
        questionNumber = 0
        clearQuestion()
    }

    /// A new difficulty changes what is in play, so it restarts the round.
    func setDifficulty(_ newValue: Difficulty) {
        guard newValue != difficulty else { return }
        difficulty = newValue
        playAgain()
    }

    // MARK: - Answering

    func choose(_ country: Country) {
        guard let target, !hasAnswered else { return }
        selected = country
        record(country == target)
    }

    func choose(city: String) {
        guard let target, !hasAnswered else { return }
        selectedCity = city
        record(city == target.capital?.name)
    }

    func submit(_ text: String) {
        guard let target, !hasAnswered else { return }
        record(subject == .capitals ? CapitalQuestion.matchesTyped(text, country: target)
            : GuessMatcher.matchesTyped(text, country: target))
    }

    /// Shows the answer and counts it as a miss.
    func giveUp() {
        guard target != nil, !hasAnswered else { return }
        record(false)
    }

    /// Moves on, or finishes the round when nothing is left.
    func next() {
        clearQuestion()
        guard let map, !queue.isEmpty else { return }
        let country = queue.removeFirst()
        target = country
        if !isTyped {
            switch subject {
            case .countries:
                options = Self.makeOptions(for: country, pool: pool, map: map)
            case .capitals:
                cityOptions = CapitalQuestion.makeOptions(for: country, pool: pool, map: map,
                                                          includesBigCity: difficulty != .easy)
            case .landmarks: break  // `LandmarkQuizModel` runs those rounds.
            }
        }
        questionNumber += 1
    }

    private func record(_ correct: Bool) {
        guard let target else { return }
        wasCorrect = correct
        if correct {
            marks[target.code] = marks[target.code] == nil ? .firstTry : .later
        } else {
            marks[target.code] = .missed
            queue.append(target)
        }
    }

    private func clearQuestion() {
        target = nil
        options = []
        selected = nil
        cityOptions = []
        selectedCity = nil
        wasCorrect = nil
    }

    // MARK: - Options

    /// Three wrong names drawn from the eight nearest places, so they're plausible.
    static func makeOptions(for target: Country, pool: [Country], map: ContinentMap) -> [Country] {
        guard let home = map.shapes[target.code]?.dot else { return [target] }
        func distance(_ country: Country) -> CGFloat {
            guard let dot = map.shapes[country.code]?.dot else { return .infinity }
            return hypot(dot.x - home.x, dot.y - home.y)
        }
        let nearby = pool.filter { $0 != target }.sorted { distance($0) < distance($1) }.prefix(8)
        return (nearby.shuffled().prefix(3) + [target]).shuffled()
    }
}

extension Country {
    /// The places on a continent that Atlas mode asks about at a given difficulty.
    static func mapPool(from places: [Country], difficulty: Difficulty) -> [Country] {
        switch difficulty {
        case .easy: places.filter { easyCodes.contains($0.code) || mapEasyExtras.contains($0.code) }
        case .normal, .hard: places
        }
    }

    /// The Easy flags alone would leave Oceania with two countries, so Easy maps add
    /// some that are easy to spot by size or position, and the best-known territories.
    static let mapEasyExtras: Set<String> = [
        "dz", "cd", "et", "ly", "mg",  // Africa
        "gt", "pa", "ht", "do",        // North America
        "bo", "ve", "py", "uy",        // South America
        "pg", "fj", "sb", "vu",        // Oceania
        "gl", "pr", "gf", "fk", "hk", "nc"  // Territories
    ]
}
