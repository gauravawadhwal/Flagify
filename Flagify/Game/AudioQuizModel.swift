import Foundation
import Observation

/// Drives the hands-free audio quiz: shows a flag, listens, phonetically matches
/// the spoken guess against the answer, flashes the result, and advances.
/// Country pool and weighting follow the global `Difficulty`.
@MainActor
@Observable
final class AudioQuizModel {
    enum Phase { case idle, listening, correct, wrong }

    private(set) var difficulty: Difficulty
    private(set) var answer: Country = Country.all.randomElement()!
    private(set) var score = 0
    private(set) var questionNumber = 0
    private(set) var phase: Phase = .idle
    private(set) var heard = ""
    private(set) var permissionDenied = false
    private(set) var unavailable = false
    /// Hints shown for the current flag: first the continent, then the first letter.
    private(set) var hintsTaken = 0

    var isRunning: Bool { phase != .idle }

    var canTakeHint: Bool { phase == .listening && hintsTaken < 2 }
    var continentHint: Continent? { hintsTaken >= 1 ? Continent.byCountryCode[answer.code] : nil }
    var letterHint: String? { hintsTaken >= 2 ? String(answer.name.prefix(1)) : nil }

    private let recognizer: FlagSpeechRecognizer
    private var advanceTask: Task<Void, Never>?
    private var silenceTask: Task<Void, Never>?
    private var restartTask: Task<Void, Never>?

    /// When the current listening session started.
    private var listeningSince = ContinuousClock.now
    /// Sessions in a row that ended almost at once without hearing a word.
    private var quickEnds = 0

    /// How long to wait after speech stops changing before counting a non-match wrong.
    private let silenceTimeout: UInt64 = 1_500_000_000   // 1.5s

    /// A session shorter than this means recognition is failing. A longer one
    /// ended because nobody spoke, which is fine to repeat.
    private let quickEndLimit: Duration
    /// Pause before listening again.
    private let restartDelay: Duration
    /// Quick ends in a row before the round gives up.
    private let maxQuickEnds = 3

    /// Chooses the next flag, given the difficulty and the flag before it.
    private let nextAnswer: (Difficulty, Country) -> Country

    /// Country names (plus common aliases) the recognizer should expect to hear.
    private let contextualStrings: [String] =
        Country.all.map(\.name) +
        ["USA", "America", "UK", "Britain", "England", "UAE", "Emirates",
         "Korea", "Holland", "Czech", "Burma", "Swaziland", "Ivory Coast"]

    init(difficulty: Difficulty = .normal,
         recognizer: FlagSpeechRecognizer? = nil,
         quickEndLimit: Duration = .seconds(1),
         restartDelay: Duration = .milliseconds(300),
         nextAnswer: @escaping (Difficulty, Country) -> Country = AudioQuizModel.randomAnswer) {
        self.difficulty = difficulty
        self.quickEndLimit = quickEndLimit
        self.restartDelay = restartDelay
        self.nextAnswer = nextAnswer
        self.recognizer = recognizer ?? SFSpeechFlagRecognizer()
        self.recognizer.onResult = { [weak self] text, isFinal in
            self?.handle(text, isFinal: isFinal)
        }
        self.recognizer.onEnd = { [weak self] in
            self?.handleEnd()
        }
    }

    func setDifficulty(_ newValue: Difficulty) {
        guard newValue != difficulty else { return }
        difficulty = newValue
        if isRunning {
            score = 0
            questionNumber = 0
            nextQuestion()
        }
    }

    // MARK: - Session control

    func start() async {
        guard phase == .idle else { return }
        permissionDenied = false
        unavailable = false
        guard await recognizer.requestPermission() else {
            permissionDenied = true
            return
        }
        score = 0
        questionNumber = 0
        quickEnds = 0
        // Get the continents ready, so that the first hint shows at once.
        Task.detached(priority: .utility) { _ = Continent.byCountryCode }
        nextQuestion()
    }

    func stop() {
        advanceTask?.cancel(); advanceTask = nil
        cancelListeningTasks()
        recognizer.stop()
        phase = .idle
        heard = ""
    }

    /// Give up on the current flag and move on (counts as wrong).
    func skip() {
        guard phase == .listening else { return }
        markWrong()
    }

    /// Shows the next hint for the current flag, and keeps listening.
    func takeHint() {
        guard canTakeHint else { return }
        hintsTaken += 1

        // Drop whatever was half said ("umm…") instead of judging it moments after the
        // hint shows. Listening afresh keeps it out of the next transcript too.
        if !isBlank(heard) {
            cancelListeningTasks()
            heard = ""
            listen()
        }
    }

    // MARK: - Flow

    private func nextQuestion() {
        cancelListeningTasks()

        answer = nextAnswer(difficulty, answer)
        questionNumber += 1
        hintsTaken = 0
        heard = ""
        phase = .listening
        listen()
    }

    private func listen() {
        do {
            try recognizer.start(contextualStrings: contextualStrings)
            listeningSince = .now
        } catch {
            giveUp()
        }
    }

    /// Ends the round because speech recognition doesn't work right now.
    private func giveUp() {
        stop()
        unavailable = true
    }

    /// The recognizer stopped by itself, so listen again for the same flag.
    private func handleEnd() {
        guard phase == .listening else { return }
        // A guess is already waiting on the silence timeout, which will judge it.
        guard isBlank(heard) else { return }

        if ContinuousClock.now - listeningSince < quickEndLimit {
            quickEnds += 1
        } else {
            quickEnds = 0
        }
        guard quickEnds < maxQuickEnds else {
            giveUp()
            return
        }

        restartTask?.cancel()
        restartTask = Task { [weak self, restartDelay] in
            try? await Task.sleep(for: restartDelay)
            guard let self, !Task.isCancelled, self.phase == .listening else { return }
            self.listen()
        }
    }

    private func cancelListeningTasks() {
        silenceTask?.cancel(); silenceTask = nil
        restartTask?.cancel(); restartTask = nil
    }

    nonisolated static func randomAnswer(for difficulty: Difficulty, excluding previous: Country) -> Country {
        let pool = Country.pool(for: difficulty)
        let candidates = pool.count > 1 ? pool.filter { $0 != previous } : pool
        guard difficulty == .hard else { return candidates.randomElement()! }

        let weights = candidates.map { Country.weight(for: $0, difficulty: .hard) }
        let total = weights.reduce(0, +)
        var r = Double.random(in: 0..<total)
        for (index, weight) in weights.enumerated() {
            r -= weight
            if r < 0 { return candidates[index] }
        }
        return candidates.last!
    }

    private func handle(_ transcript: String, isFinal: Bool) {
        guard phase == .listening else { return }
        let text = isReadingHint(transcript) ? "" : transcript
        heard = text
        if !isBlank(text) { quickEnds = 0 }

        if GuessMatcher.matches(text, country: answer) {
            markCorrect()
            return
        }
        if isFinal && !isBlank(text) {
            markWrong()
            return
        }
        // Recognizer often never reports `isFinal` for on-device live audio,
        // so deny a non-matching guess once the heard text stops changing.
        if !isBlank(text) {
            scheduleSilenceTimeout()
        }
    }

    private func markCorrect() {
        cancelListeningTasks()
        recognizer.stop()
        score += 1
        phase = .correct
        scheduleAdvance()
    }

    private func markWrong() {
        cancelListeningTasks()
        recognizer.stop()
        phase = .wrong
        scheduleAdvance()
    }

    private func scheduleSilenceTimeout() {
        silenceTask?.cancel()
        silenceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: self?.silenceTimeout ?? 1_500_000_000)
            guard let self, !Task.isCancelled, self.phase == .listening, !self.isBlank(self.heard) else { return }
            self.markWrong()
        }
    }

    private func scheduleAdvance() {
        advanceTask?.cancel()
        advanceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 950_000_000)
            guard let self, !Task.isCancelled else { return }
            if self.phase == .correct || self.phase == .wrong { self.nextQuestion() }
        }
    }

    /// Whether all that was said is a hint, read out loud. That's thinking, not guessing, and
    /// "Africa" would otherwise count for South Africa.
    private func isReadingHint(_ text: String) -> Bool {
        let hints = [continentHint?.rawValue, letterHint].compactMap { $0 }
        let readings = hints + [hints.joined(separator: " ")]
        let said = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return readings.contains { $0.caseInsensitiveCompare(said) == .orderedSame }
    }

    private func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
