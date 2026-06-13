import Foundation
import Observation

/// Drives the hands-free audio quiz: shows a flag, listens, phonetically matches
/// the spoken guess against the answer, flashes the result, and advances.
@MainActor
@Observable
final class AudioQuizModel {
    enum Phase { case idle, listening, correct, wrong }

    private(set) var answer: Country = Country.all.randomElement()!
    private(set) var score = 0
    private(set) var questionNumber = 0
    private(set) var phase: Phase = .idle
    private(set) var heard = ""
    private(set) var permissionDenied = false
    private(set) var unavailable = false

    var isRunning: Bool { phase != .idle }

    private let recognizer: FlagSpeechRecognizer
    private var advanceTask: Task<Void, Never>?
    private var silenceTask: Task<Void, Never>?

    /// How long to wait after speech stops changing before counting a non-match wrong.
    private let silenceTimeout: UInt64 = 1_500_000_000   // 1.5s

    /// Country names (plus a few common aliases) fed to the recognizer as hints.
    private let contextualStrings: [String] =
        Country.all.map(\.name) +
        ["USA", "America", "UK", "Britain", "England", "UAE", "Emirates", "Korea", "Holland", "Czech"]

    init(recognizer: FlagSpeechRecognizer? = nil) {
        self.recognizer = recognizer ?? SFSpeechFlagRecognizer()
        self.recognizer.onResult = { [weak self] text, isFinal in
            self?.handle(text, isFinal: isFinal)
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
        nextQuestion()
    }

    func stop() {
        advanceTask?.cancel(); advanceTask = nil
        silenceTask?.cancel(); silenceTask = nil
        recognizer.stop()
        phase = .idle
        heard = ""
    }

    /// Give up on the current flag and move on (counts as wrong).
    func skip() {
        guard phase == .listening else { return }
        markWrong()
    }

    // MARK: - Flow

    private func nextQuestion() {
        silenceTask?.cancel(); silenceTask = nil

        let previous = answer
        var pick = Country.all.randomElement()!
        while pick == previous && Country.all.count > 1 { pick = Country.all.randomElement()! }

        answer = pick
        questionNumber += 1
        heard = ""
        phase = .listening

        do {
            try recognizer.start(contextualStrings: contextualStrings)
        } catch {
            unavailable = true
            phase = .idle
        }
    }

    private func handle(_ text: String, isFinal: Bool) {
        guard phase == .listening else { return }
        heard = text

        let matched = GuessMatcher.matches(text, country: answer)

        if matched {
            markCorrect()
            return
        }
        if isFinal && !isBlank(text) {
            markWrong()
            return
        }
        // Fallback: recognizer often never reports `isFinal` for on-device live audio,
        // so deny a non-matching guess once the heard text stops changing.
        if !isBlank(text) {
            scheduleSilenceTimeout()
        }
    }

    private func markCorrect() {
        silenceTask?.cancel(); silenceTask = nil
        recognizer.stop()
        score += 1
        phase = .correct
        scheduleAdvance()
    }

    private func markWrong() {
        silenceTask?.cancel(); silenceTask = nil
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

    private func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
