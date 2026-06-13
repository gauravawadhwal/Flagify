import Foundation
import Observation

/// Drives the flag quiz: tracks the current question, the player's choice, and the score.
@Observable
final class QuizGame {
    private(set) var answer: Country
    private(set) var options: [Country]
    private(set) var selected: Country?
    private(set) var score = 0
    private(set) var questionNumber = 1

    var hasAnswered: Bool { selected != nil }
    var pickedCorrectly: Bool { selected == answer }

    init() {
        let question = QuizGame.makeQuestion()
        answer = question.answer
        options = question.options
    }

    /// Records the player's choice for the current question (ignored once answered).
    func select(_ country: Country) {
        guard selected == nil else { return }
        selected = country
        if country == answer { score += 1 }
    }

    /// Advances to a fresh question.
    func next() {
        let question = QuizGame.makeQuestion(excluding: answer)
        answer = question.answer
        options = question.options
        selected = nil
        questionNumber += 1
    }

    /// Builds a question: one correct country plus three random distractors, shuffled.
    private static func makeQuestion(excluding previous: Country? = nil) -> (answer: Country, options: [Country]) {
        var pool = Country.all
        if let previous, pool.count > 4 {
            pool.removeAll { $0 == previous }
        }
        let answer = pool.randomElement()!

        var distractorPool = Country.all
        distractorPool.removeAll { $0 == answer }
        let distractors = distractorPool.shuffled().prefix(3)

        let options = (Array(distractors) + [answer]).shuffled()
        return (answer, options)
    }
}
