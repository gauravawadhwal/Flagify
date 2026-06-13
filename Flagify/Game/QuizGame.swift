import Foundation
import Observation

/// Difficulty modes for the quiz.
enum GameMode: String, CaseIterable, Identifiable {
    case normal = "Normal"
    case hard = "Hard"

    var id: String { rawValue }

    var caption: String {
        switch self {
        case .normal: "All countries, mixed difficulty"
        case .hard: "Obscure flags & tricky look-alikes"
        }
    }
}

/// Drives the flag quiz: tracks the current question, the player's choice, and the score.
@Observable
final class QuizGame {
    /// Switching mode restarts the game so the score stays fair.
    var mode: GameMode = .normal {
        didSet { if oldValue != mode { restart() } }
    }

    private(set) var answer: Country
    private(set) var options: [Country]
    private(set) var selected: Country?
    private(set) var score = 0
    private(set) var questionNumber = 1

    var hasAnswered: Bool { selected != nil }
    var pickedCorrectly: Bool { selected == answer }

    init() {
        let question = QuizGame.makeQuestion(mode: .normal, excluding: nil)
        answer = question.answer
        options = question.options
    }

    /// Records the player's choice for the current question (ignored once answered).
    func select(_ country: Country) {
        guard selected == nil else { return }
        selected = country
        if country == answer { score += 1 }
    }

    /// Advances to a fresh question in the current mode.
    func next() {
        let question = QuizGame.makeQuestion(mode: mode, excluding: answer)
        answer = question.answer
        options = question.options
        selected = nil
        questionNumber += 1
    }

    /// Resets the score and starts a fresh question for the current mode.
    func restart() {
        let question = QuizGame.makeQuestion(mode: mode, excluding: nil)
        answer = question.answer
        options = question.options
        selected = nil
        score = 0
        questionNumber = 1
    }

    // MARK: - Question generation

    private static func makeQuestion(mode: GameMode, excluding previous: Country?)
        -> (answer: Country, options: [Country]) {
        let answer = pickAnswer(mode: mode, excluding: previous)
        let distractors = pickDistractors(for: answer, mode: mode)
        let options = (distractors + [answer]).shuffled()
        return (answer, options)
    }

    /// Normal: uniform random. Hard: weighted heavily toward obscure (low-fame) flags.
    private static func pickAnswer(mode: GameMode, excluding previous: Country?) -> Country {
        let pool = Country.all.filter { previous == nil || $0 != previous! }
        switch mode {
        case .normal:
            return pool.randomElement()!
        case .hard:
            let weights = pool.map { pow(Double(6 - $0.fame), 2.0) }   // fame 1 → weight 25, fame 5 → weight 1
            let total = weights.reduce(0, +)
            var r = Double.random(in: 0..<total)
            for (index, weight) in weights.enumerated() {
                r -= weight
                if r < 0 { return pool[index] }
            }
            return pool.last!
        }
    }

    /// Hard mode prefers look-alike flags (same visual family) as the wrong answers,
    /// then fills any remaining slots at random. Normal mode is fully random.
    private static func pickDistractors(for answer: Country, mode: GameMode) -> [Country] {
        var chosen: [Country] = []

        if mode == .hard, let family = answer.family {
            chosen = Country.all.filter { $0.family == family && $0 != answer }.shuffled()
        }

        if chosen.count < 3 {
            let pool = Country.all.filter { $0 != answer && !chosen.contains($0) }.shuffled()
            chosen += pool.prefix(3 - chosen.count)
        }

        return Array(chosen.prefix(3))
    }
}
