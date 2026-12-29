import Foundation
import Observation

/// Drives the landmarks game in Atlas mode. It works like `MapQuizModel`: one landmark at a
/// time lights up, and missed ones come back until every one has been named.
@MainActor
@Observable
final class LandmarkQuizModel {
    typealias Mark = MapQuizModel.Mark

    private(set) var difficulty: Difficulty
    /// The continent being played, or nil when no round is running.
    private(set) var map: ContinentMap?
    private(set) var pool: [Landmark] = []
    /// Marks keyed by landmark id.
    private(set) var marks: [String: Mark] = [:]
    private(set) var target: Landmark?
    /// The four names to choose from. Empty in Hard, where the name is typed.
    private(set) var options: [Landmark] = []
    private(set) var selected: Landmark?
    /// nil until the current question is answered.
    private(set) var wasCorrect: Bool?
    private(set) var questionNumber = 0

    private var queue: [Landmark] = []

    var hasAnswered: Bool { wasCorrect != nil }
    var isFinished: Bool { map != nil && target == nil }
    var isTyped: Bool { difficulty == .hard }
    var filledCount: Int { marks.values.filter { $0 != .missed }.count }
    var firstTryCount: Int { marks.values.filter { $0 == .firstTry }.count }
    var neededMoreTries: [Landmark] { pool.filter { marks[$0.id] == .later } }

    init(difficulty: Difficulty = .normal) {
        self.difficulty = difficulty
    }

    func start(_ map: ContinentMap) {
        self.map = map
        pool = LandmarkQuestion.pool(on: map.continent, difficulty: difficulty)
        marks = [:]
        queue = pool.shuffled()
        questionNumber = 0
        next()
    }

    func playAgain() {
        if let map { start(map) }
    }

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

    func choose(_ landmark: Landmark) {
        guard let target, !hasAnswered else { return }
        selected = landmark
        record(landmark == target)
    }

    func submit(_ text: String) {
        guard let target, !hasAnswered else { return }
        record(LandmarkQuestion.matchesTyped(text, landmark: target))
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
        let landmark = queue.removeFirst()
        target = landmark
        if !isTyped { options = LandmarkQuestion.makeOptions(for: landmark, on: map.continent) }
        questionNumber += 1
    }

    private func record(_ correct: Bool) {
        guard let target else { return }
        wasCorrect = correct
        if correct {
            marks[target.id] = marks[target.id] == nil ? .firstTry : .later
        } else {
            marks[target.id] = .missed
            queue.append(target)
        }
    }

    private func clearQuestion() {
        target = nil
        options = []
        selected = nil
        wasCorrect = nil
    }
}
