import XCTest
@testable import Flagify

/// Tests for how `SFSpeechFlagRecognizer` passes on recognition callbacks.
/// They feed callbacks in directly, so no microphone is involved.
@MainActor
final class SpeechRecognizerTests: XCTestCase {

    private let recognizer = SFSpeechFlagRecognizer()
    private var results: [String] = []
    private var endCount = 0

    private func observe() {
        recognizer.onResult = { [unowned self] text, _ in self.results.append(text) }
        recognizer.onEnd = { [unowned self] in self.endCount += 1 }
    }

    func testAnErrorIsReportedAsTheEndOnce() {
        observe()
        let session = recognizer.session

        recognizer.receive(text: nil, isFinal: false, failed: true, session: session)
        recognizer.receive(text: nil, isFinal: false, failed: true, session: session)

        XCTAssertEqual(endCount, 1)
        XCTAssertEqual(results, [])
    }

    func testAFinalResultIsDeliveredThenReportedAsTheEnd() {
        observe()

        recognizer.receive(text: "", isFinal: true, failed: false, session: recognizer.session)

        XCTAssertEqual(results, [""])
        XCTAssertEqual(endCount, 1)
    }

    func testAPartialResultDoesNotEndTheSession() {
        observe()

        recognizer.receive(text: "fran", isFinal: false, failed: false, session: recognizer.session)

        XCTAssertEqual(results, ["fran"])
        XCTAssertEqual(endCount, 0)
    }

    func testLateCallbacksFromAnEarlierSessionAreIgnored() {
        observe()
        let earlier = recognizer.session
        recognizer.stop()
        let current = recognizer.session

        recognizer.receive(text: "france", isFinal: true, failed: true, session: earlier)

        XCTAssertEqual(results, [])
        XCTAssertEqual(endCount, 0)
        XCTAssertEqual(recognizer.session, current)
    }

    func testNoEndIsReportedWhenTheResultMadeTheCallerStop() {
        observe()
        recognizer.onResult = { [unowned self] _, _ in self.recognizer.stop() }

        recognizer.receive(text: "france", isFinal: true, failed: false, session: recognizer.session)

        XCTAssertEqual(endCount, 0)
    }
}
