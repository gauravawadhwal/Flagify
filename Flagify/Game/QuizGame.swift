import Foundation
import Observation

/// Drives the tap quiz: the current question, the player's choice, and the score.
/// The country pool and selection weighting come from the global `Difficulty`.
@MainActor
@Observable
final class QuizGame {
    private(set) var difficulty: Difficulty
    private(set) var answer: Country
    private(set) var options: [Country]
    private(set) var selected: Country?
    private(set) var score = 0
    private(set) var questionNumber = 1

    var hasAnswered: Bool { selected != nil }
    var pickedCorrectly: Bool { selected == answer }

    init(difficulty: Difficulty = .normal) {
        self.difficulty = difficulty
        let question = QuizGame.makeQuestion(difficulty: difficulty, excluding: nil)
        answer = question.answer
        options = question.options
    }

    func setDifficulty(_ newValue: Difficulty) {
        guard newValue != difficulty else { return }
        difficulty = newValue
        restart()
    }

    func select(_ country: Country) {
        guard selected == nil else { return }
        selected = country
        if country == answer { score += 1 }
    }

    func next() {
        let question = QuizGame.makeQuestion(difficulty: difficulty, excluding: answer)
        answer = question.answer
        options = question.options
        selected = nil
        questionNumber += 1
    }

    /// Resets the score and starts fresh for the current difficulty.
    func restart() {
        let question = QuizGame.makeQuestion(difficulty: difficulty, excluding: nil)
        answer = question.answer
        options = question.options
        selected = nil
        score = 0
        questionNumber = 1
    }

    // MARK: - Question generation

    private static func makeQuestion(difficulty: Difficulty, excluding previous: Country?)
        -> (answer: Country, options: [Country]) {
        let answer = pickAnswer(difficulty: difficulty, excluding: previous)
        let distractors = pickDistractors(for: answer, difficulty: difficulty)
        return (answer, (distractors + [answer]).shuffled())
    }

    private static func pickAnswer(difficulty: Difficulty, excluding previous: Country?) -> Country {
        let pool = Country.pool(for: difficulty).filter { previous == nil || $0 != previous! }
        guard difficulty == .hard else { return pool.randomElement()! }

        let weights = pool.map { Country.weight(for: $0, difficulty: .hard) }
        let total = weights.reduce(0, +)
        var r = Double.random(in: 0..<total)
        for (index, weight) in weights.enumerated() {
            r -= weight
            if r < 0 { return pool[index] }
        }
        return pool.last!
    }

    /// Hard mode prefers look-alike flags (same visual family) as wrong answers;
    /// otherwise the distractors are random from the same difficulty pool.
    private static func pickDistractors(for answer: Country, difficulty: Difficulty) -> [Country] {
        var chosen: [Country] = []

        if difficulty == .hard, let family = answer.family {
            chosen = Country.all.filter { $0.family == family && $0 != answer }.shuffled()
        }

        let pool = Country.pool(for: difficulty)
        if chosen.count < 3 {
            let extra = pool.filter { $0 != answer && !chosen.contains($0) }.shuffled()
            chosen += extra.prefix(3 - chosen.count)
        }
        // Safety net for a tiny pool (shouldn't trigger with the current sets).
        if chosen.count < 3 {
            let extra = Country.all.filter { $0 != answer && !chosen.contains($0) }.shuffled()
            chosen += extra.prefix(3 - chosen.count)
        }

        return Array(chosen.prefix(3))
    }
}
