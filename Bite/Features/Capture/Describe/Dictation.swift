import BiteDomain
import Foundation
import OSLog
import Observation

/// Start/stop dictation for Describe (PRD CAP-4): listens from Start until Stop and reports
/// the transcript as it grows. Audio never leaves the transcriber.
@Observable
final class Dictation {
    /// How many recent microphone levels the waveform shows.
    static let levelHistory = 40

    enum State: Equatable {
        case idle
        /// Waiting for access or the microphone, or downloading the on-device model.
        case preparing(downloadProgress: Double?)
        case listening
        /// Transcribing the last words after Stop.
        case finishing
    }

    private(set) var state: State = .idle {
        didSet {
            if state == .idle { levels = [] }
        }
    }
    /// The latest microphone levels, oldest first, each from 0 to 1.
    private(set) var levels: [Double] = []
    /// Why the last dictation stopped early, if it did.
    private(set) var problem: DictationProblem?

    var isActive: Bool { state != .idle }

    @ObservationIgnored private let transcriber: any SpeechTranscribing
    /// How long the last words may take after Stop before dictation gives up on them.
    @ObservationIgnored private let finishTimeout: Duration
    @ObservationIgnored private var task: Task<Void, Never>?
    /// False once Stop is tapped, so a session that starts late stops at once.
    @ObservationIgnored private var wantsToListen = false
    @ObservationIgnored private var session: UUID?
    @ObservationIgnored private var meter = LevelMeter()

    init(transcriber: any SpeechTranscribing, finishTimeout: Duration = .seconds(4)) {
        self.transcriber = transcriber
        self.finishTimeout = finishTimeout
    }

    /// Starts listening. `onTranscript` receives the whole transcript so far, each time it changes.
    func start(locale: Locale, onTranscript: @escaping (String) -> Void) {
        guard task == nil else { return }
        problem = nil
        levels = []
        meter = LevelMeter()
        wantsToListen = true
        state = .preparing(downloadProgress: nil)
        let transcriber = transcriber
        let session = UUID()
        self.session = session
        task = Task {
            var problem: DictationProblem?
            do {
                for try await event in transcriber.transcribe(locale: locale) {
                    guard session == self.session else { break }
                    switch event {
                    case .downloadProgress(let progress):
                        state = .preparing(downloadProgress: progress)
                    case .listening:
                        if wantsToListen {
                            state = .listening
                        } else {
                            beginFinishing()
                            await transcriber.finish()
                        }
                    case .level(let decibels):
                        levels.append(meter.level(forDecibels: decibels))
                        if levels.count > Self.levelHistory {
                            levels.removeFirst(levels.count - Self.levelHistory)
                        }
                    case .transcript(let text):
                        onTranscript(text)
                    }
                }
            } catch let error as SpeechError {
                problem = DictationProblem(error)
            } catch {
                if !(error is CancellationError) {
                    Log.capture.error("Dictation failed: \(error)")
                    problem = .microphoneUnavailable
                }
            }
            guard session == self.session else { return }
            self.problem = problem
            self.session = nil
            state = .idle
            task = nil
        }
    }

    /// Stops listening; the last words are still transcribed, unless the recogniser takes
    /// longer than `finishTimeout`. The transcript so far stays in the field either way.
    func finish() {
        wantsToListen = false
        guard task != nil else { return }
        if state == .listening {
            beginFinishing()
        }
        let transcriber = transcriber
        Task { await transcriber.finish() }
    }

    private func beginFinishing() {
        state = .finishing
        let session = session
        let timeout = finishTimeout
        Task { [weak self] in
            try? await Task.sleep(for: timeout)
            guard let self, self.session == session, self.state == .finishing else { return }
            Log.capture.error("Dictation didn't finish within \(timeout); keeping the transcript so far")
            self.cancel()
        }
    }

    /// Stops at once, dropping words not yet transcribed.
    func cancel() {
        wantsToListen = false
        session = nil
        task?.cancel()
        task = nil
        state = .idle
    }
}

/// Turns microphone decibels into waveform heights from 0 to 1 that suit the voice in the room:
/// the scale follows the recent loudest window, so quiet speech still fills the bars, and the
/// background hum below it stays flat.
struct LevelMeter {
    /// Quieter than this is always silence.
    static let floor = -60.0
    /// Levels this far under the recent peak are background noise.
    static let gate = 30.0
    /// The narrowest range of decibels the bars cover, so a lone loud window doesn't flatten
    /// everything else.
    static let minimumSpan = 25.0
    /// How far the peak falls each 50 ms window, so the scale relaxes after a loud word.
    static let peakDecay = 0.5
    /// How much of the last height remains next window, so bars fall smoothly.
    static let release = 0.6

    private var peak = floor
    private var height = 0.0

    mutating func level(forDecibels decibels: Double) -> Double {
        peak = max(decibels, peak - Self.peakDecay)
        var target = 0.0
        if decibels > Self.floor, decibels > peak - Self.gate {
            let span = max(Self.minimumSpan, peak - Self.floor)
            let position = min(max((decibels - (peak - span)) / span, 0), 1)
            target = pow(position, 0.7)
        }
        height = max(target, height * Self.release)
        return height
    }
}

/// Why dictation couldn't run, in words the Describe screen can show.
enum DictationProblem: Equatable {
    case denied
    case restricted
    case unsupportedLanguage
    case modelUnavailable
    case microphoneUnavailable

    init(_ error: SpeechError) {
        switch error {
        case .denied: self = .denied
        case .restricted: self = .restricted
        case .unsupportedLocale: self = .unsupportedLanguage
        case .modelUnavailable: self = .modelUnavailable
        case .audioUnavailable: self = .microphoneUnavailable
        }
    }

    var message: LocalizedStringResource {
        switch self {
        case .denied: .dictationDeniedMessage
        case .restricted: .dictationRestrictedMessage
        case .unsupportedLanguage: .dictationUnsupportedMessage
        case .modelUnavailable: .dictationModelUnavailableMessage
        case .microphoneUnavailable: .dictationMicrophoneUnavailableMessage
        }
    }
}
