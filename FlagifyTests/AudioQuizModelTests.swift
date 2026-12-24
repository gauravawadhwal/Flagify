import XCTest
@testable import Flagify

/// Tests for how the voice quiz copes when listening ends by itself.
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
    private func startedModel(quickEndLimit: Duration) async -> AudioQuizModel {
        let model = AudioQuizModel(recognizer: recognizer,
                                   quickEndLimit: quickEndLimit,
                                   restartDelay: .milliseconds(1))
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
}
