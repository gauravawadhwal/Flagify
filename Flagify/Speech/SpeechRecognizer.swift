import Foundation
import Speech
import AVFoundation

/// Abstraction over a live speech-to-text engine.
///
/// The quiz talks only to this protocol, so the backend (currently the classic
/// `SFSpeechRecognizer`) can later be swapped for iOS 26's `SpeechAnalyzer` — or
/// the improved iOS 27 on-device models — by adding one new conformer, with no
/// changes to the game or UI.
@MainActor
protocol FlagSpeechRecognizer: AnyObject {
    /// Invoked with (transcript, isFinal) as speech is recognized.
    var onResult: ((String, Bool) -> Void)? { get set }
    /// Invoked when listening ends by itself, through an error or after a final
    /// result. The engine is already stopped by then and hears nothing until the
    /// next `start`. Not invoked when the caller ends the session with `stop`.
    var onEnd: (() -> Void)? { get set }
    /// Requests mic + speech-recognition permission. Returns true if both granted.
    func requestPermission() async -> Bool
    /// Starts listening. `contextualStrings` biases recognition toward expected words.
    func start(contextualStrings: [String]) throws
    /// Stops listening and tears down the audio session.
    func stop()
}

enum SpeechError: LocalizedError {
    case unavailable
    var errorDescription: String? { "Speech recognition isn't available right now." }
}

/// On-device speech recognition built on Apple's Speech framework + AVAudioEngine.
@MainActor
final class SFSpeechFlagRecognizer: FlagSpeechRecognizer {
    var onResult: ((String, Bool) -> Void)?
    var onEnd: (() -> Void)?

    /// Identifies the current listening session. Every `stop` moves it on, so
    /// callbacks still in flight from an earlier session can be told apart.
    private(set) var session = 0

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var isTapInstalled = false

    func requestPermission() async -> Bool {
        let speechAuthorized = await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0 == .authorized) }
        }
        guard speechAuthorized else { return false }

        return await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            AVAudioApplication.requestRecordPermission { cont.resume(returning: $0) }
        }
    }

    func start(contextualStrings: [String]) throws {
        guard let recognizer, recognizer.isAvailable else { throw SpeechError.unavailable }

        stop()   // ensure a clean slate
        var isStarted = false
        defer { if !isStarted { stop() } }

        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.record, mode: .measurement, options: [.duckOthers])
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        request.contextualStrings = contextualStrings
        if #available(iOS 16.0, *) { request.addsPunctuation = false }
        self.request = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        // Installing a tap with an empty format (no usable microphone) crashes.
        guard format.sampleRate > 0, format.channelCount > 0 else { throw SpeechError.unavailable }
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak request] buffer, _ in
            request?.append(buffer)
        }
        isTapInstalled = true

        audioEngine.prepare()
        try audioEngine.start()

        let session = self.session
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in
                self?.receive(text: text, isFinal: isFinal, failed: failed, session: session)
            }
        }
        isStarted = true
    }

    /// Passes on one recognition callback, and reports the end of the session if
    /// that was its last one and the caller hasn't already stopped or restarted.
    func receive(text: String?, isFinal: Bool, failed: Bool, session: Int) {
        guard session == self.session else { return }
        if let text { onResult?(text, isFinal) }

        guard isFinal || failed, session == self.session else { return }
        stop()
        onEnd?()
    }

    func stop() {
        session += 1
        if audioEngine.isRunning { audioEngine.stop() }
        if isTapInstalled {
            // The engine may have stopped by itself, e.g. for a phone call. A tap
            // left behind would crash the next `start`.
            audioEngine.inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }
        request?.endAudio()
        request = nil
        task?.cancel()
        task = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
