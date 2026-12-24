import XCTest
@testable import Flagify

/// Tests for how the voice quiz copes when listening ends by itself, and for its hints.
@MainActor
final class AudioQuizModelTests: XCTestCase {

    /// Stands in for the microphone and Apple's speech engine.
    private final class FakeRecognizer: FlagSpeechRecognizer {
        var onResult: ((String, Bool) -> Void)?
        var onEnd: (() -> Void)?
        private(set) var startCount = 0
        private(set) var isListening = false
        var startError: Error?

        func requestPermission() async -> Bool { true }

        func start(contextualStrings: [String]) throws {
            if let startError { throw startError }
            startCount += 1
            isListening = true
        }

        func stop() { isListening = false }

        /// Ends the session the way an error or a finished recognition does.
        func endByItself() {
            isListening = false
            onEnd?()
        }
    }

    private let recognizer = FakeRecognizer()

    /// `quickEndLimit` decides how the model reads every end in a test:
    /// `.zero` makes them all look like silence, an hour makes them all failures.
    /// `code` fixes the flag, for tests that depend on which country it is.
    private func startedModel(quickEndLimit: Duration = .zero, code: String? = nil) async -> AudioQuizModel {
        let country = Country.all.first { $0.code == code }
        let model = AudioQuizModel(recognizer: recognizer,
                                   quickEndLimit: quickEndLimit,
                                   restartDelay: .milliseconds(1),
                                   nextAnswer: { country ?? AudioQuizModel.randomAnswer(for: $0, excluding: $1) })
        await model.start()
        XCTAssertEqual(model.phase, .listening)
        XCTAssertEqual(recognizer.startCount, 1)
        return model
    }

    private func waitUntil(_ message: String, timeout: Duration = .seconds(5),
                           file: StaticString = #filePath, line: UInt = #line,
                           _ condition: () -> Bool) async {
        let deadline = ContinuousClock.now + timeout
        while !condition() {
            guard ContinuousClock.now < deadline else {
                XCTFail("Timed out: \(message)", file: file, line: line)
                return
            }
            try? await Task.sleep(for: .milliseconds(2))
        }
    }

    // MARK: - Recovering

    func testListensAgainForTheSameFlagWhenListeningEnds() async {
        let model = await startedModel(quickEndLimit: .seconds(3600))
        let answer = model.answer

        recognizer.endByItself()
        await waitUntil("listening again") { recognizer.isListening }

        XCTAssertEqual(recognizer.startCount, 2)
        XCTAssertEqual(model.phase, .listening)
        XCTAssertEqual(model.answer, answer)
        XCTAssertEqual(model.questionNumber, 1)

        recognizer.onResult?(answer.name, false)
        XCTAssertEqual(model.phase, .correct)
        XCTAssertEqual(model.score, 1)
        model.stop()
    }

    func testListensAgainAfterABlankFinalResult() async {
        let model = await startedModel(quickEndLimit: .seconds(3600))

        recognizer.onResult?("", true)
        recognizer.endByItself()
        await waitUntil("listening again") { recognizer.isListening }

        XCTAssertEqual(model.phase, .listening)
        model.stop()
    }

    func testLongSilenceNeverEndsTheRound() async {
        let model = await startedModel(quickEndLimit: .zero)

        for restart in 2...12 {
            recognizer.endByItself()
            await waitUntil("restart \(restart)") { recognizer.startCount == restart }
        }

        XCTAssertEqual(model.phase, .listening)
        XCTAssertFalse(model.unavailable)
        model.stop()
    }

    // MARK: - Giving up

    func testGivesUpWhenListeningKeepsFailingAtOnce() async {
        let model = await startedModel(quickEndLimit: .seconds(3600))

        for restart in 2...3 {
            recognizer.endByItself()
            await waitUntil("restart \(restart)") { recognizer.startCount == restart }
        }
        recognizer.endByItself()

        XCTAssertEqual(model.phase, .idle)
        XCTAssertTrue(model.unavailable)
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(recognizer.startCount, 3)
    }

    func testHearingAWordResetsTheFailureCount() async {
        let model = await startedModel(quickEndLimit: .seconds(3600))

        for restart in 2...3 {
            recognizer.endByItself()
            await waitUntil("restart \(restart)") { recognizer.startCount == restart }
        }
        recognizer.onResult?("zzz", false)
        recognizer.onResult?("", false)
        recognizer.endByItself()
        await waitUntil("restart 4") { recognizer.startCount == 4 }

        XCTAssertEqual(model.phase, .listening)
        XCTAssertFalse(model.unavailable)
        model.stop()
    }

    func testEndsTheRoundWhenListeningCannotRestart() async {
        let model = await startedModel(quickEndLimit: .seconds(3600))

        recognizer.startError = SpeechError.unavailable
        recognizer.endByItself()
        await waitUntil("round over") { model.phase == .idle }

        XCTAssertTrue(model.unavailable)
    }

    // MARK: - Leaving things alone

    func testAGuessAlreadyHeardIsStillJudged() async {
        let model = await startedModel(quickEndLimit: .seconds(3600))

        recognizer.onResult?("zzz", false)
        recognizer.endByItself()
        await waitUntil("guess judged") { model.phase == .wrong }

        XCTAssertEqual(recognizer.startCount, 1)
        XCTAssertEqual(model.heard, "zzz")
        model.stop()
    }

    func testStopCancelsAPendingRestart() async {
        let model = await startedModel(quickEndLimit: .seconds(3600))

        recognizer.endByItself()
        model.stop()
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(recognizer.startCount, 1)
        XCTAssertEqual(model.phase, .idle)
        XCTAssertFalse(model.unavailable)
    }

    func testSkipCancelsAPendingRestart() async {
        let model = await startedModel(quickEndLimit: .seconds(3600))

        recognizer.endByItself()
        model.skip()
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(recognizer.startCount, 1)
        XCTAssertEqual(model.phase, .wrong)
        model.stop()
    }

    // MARK: - Hints

    func testHintsShowTheContinentThenTheFirstLetter() async {
        let model = await startedModel(code: "ke")
        XCTAssertNil(model.continentHint)
        XCTAssertNil(model.letterHint)

        model.takeHint()
        XCTAssertEqual(model.continentHint, .africa)
        XCTAssertNil(model.letterHint)
        XCTAssertTrue(model.canTakeHint)

        model.takeHint()
        XCTAssertEqual(model.continentHint, .africa)
        XCTAssertEqual(model.letterHint, "K")
        XCTAssertFalse(model.canTakeHint)

        model.takeHint()
        XCTAssertEqual(model.hintsTaken, 2)
        model.stop()
    }

    func testAHintKeepsListeningForTheSameFlag() async {
        let model = await startedModel(code: "ke")

        model.takeHint()

        XCTAssertEqual(model.phase, .listening)
        XCTAssertTrue(recognizer.isListening)
        XCTAssertEqual(recognizer.startCount, 1)
        XCTAssertEqual(model.questionNumber, 1)
        XCTAssertEqual(model.score, 0)
        model.stop()
    }

    func testARightAnswerAfterBothHintsScores() async {
        let model = await startedModel(code: "ke")

        model.takeHint()
        model.takeHint()
        recognizer.onResult?("Kenya", false)

        XCTAssertEqual(model.phase, .correct)
        XCTAssertEqual(model.score, 1)
        XCTAssertFalse(model.canTakeHint)
        model.stop()
    }

    func testHintsStartOverWithTheNextFlag() async {
        let model = await startedModel(code: "ke")

        model.takeHint()
        model.takeHint()
        model.skip()
        await waitUntil("next flag") { model.questionNumber == 2 }

        XCTAssertEqual(model.hintsTaken, 0)
        XCTAssertNil(model.continentHint)
        XCTAssertTrue(model.canTakeHint)
        model.stop()
    }

    func testNoHintsOutsideARound() async {
        let model = await startedModel(code: "ke")
        model.stop()

        model.takeHint()

        XCTAssertFalse(model.canTakeHint)
        XCTAssertEqual(model.hintsTaken, 0)
    }

    func testAHintDropsWhatWasHalfSaid() async {
        let model = await startedModel(code: "ke")

        recognizer.onResult?("umm", false)
        model.takeHint()

        XCTAssertEqual(model.heard, "")
        XCTAssertTrue(recognizer.isListening)
        XCTAssertEqual(recognizer.startCount, 2)
        // Longer than the wait before a guess is judged.
        try? await Task.sleep(for: .seconds(2))
        XCTAssertEqual(model.phase, .listening)
        model.stop()
    }

    func testReadingAHintOutLoudIsNotAGuess() async {
        // Without the hint, "Africa" is close enough to count for South Africa.
        let model = await startedModel(code: "za")
        model.takeHint()
        model.takeHint()

        for text in ["Africa", "africa s", "S"] {
            recognizer.onResult?(text, true)
            XCTAssertEqual(model.phase, .listening, text)
        }

        recognizer.onResult?("Africa South Africa", false)
        XCTAssertEqual(model.phase, .correct)
        model.stop()
    }

    func testAmericaStillCountsAfterTheNorthAmericaHint() async {
        let model = await startedModel(code: "us")
        model.takeHint()

        recognizer.onResult?("North America", false)
        XCTAssertEqual(model.phase, .listening)
        recognizer.onResult?("America", false)
        XCTAssertEqual(model.phase, .correct)
        model.stop()
    }
}
