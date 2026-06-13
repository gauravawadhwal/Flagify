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

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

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

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        request.contextualStrings = contextualStrings
        if #available(iOS 16.0, *) { request.addsPunctuation = false }
        self.request = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak request] buffer, _ in
            request?.append(buffer)
        }

        audioEngine.prepare()
        try audioEngine.start()

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            if let result {
                let text = result.bestTranscription.formattedString
                let isFinal = result.isFinal
                Task { @MainActor in self?.onResult?(text, isFinal) }
            }
            if error != nil {
                Task { @MainActor in self?.stop() }
            }
        }
    }

    func stop() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        request?.endAudio()
        request = nil
        task?.cancel()
        task = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
