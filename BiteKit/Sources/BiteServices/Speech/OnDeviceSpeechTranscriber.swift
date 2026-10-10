import AVFAudio
import BiteDomain
import Foundation
import OSLog
import Speech

/// Transcribes speech on-device (PRD CAP-4, ADR-008). Audio is streamed from the microphone
/// into the recogniser and never written to disk.
///
/// Uses `SpeechAnalyzer` with `SpeechTranscriber`, downloading the on-device model through
/// `AssetInventory` when needed. Locales `SpeechTranscriber` doesn't support fall back to
/// `SFSpeechRecognizer` with on-device recognition required, so nothing leaves the device.
public actor OnDeviceSpeechTranscriber: SpeechTranscribing {
    /// The running session's stop action.
    private var stop: (@Sendable () async -> Void)?
    private let log = Logger(subsystem: "com.kushagrasinha.Bite", category: "speech")

    /// Creates a transcriber.
    public init() {}

    // MARK: SpeechTranscribing

    /// Whether transcription can run for `locale` right now.
    public func availability(for locale: Locale) async -> SpeechAvailability {
        if AVAudioApplication.shared.recordPermission == .denied {
            return .denied
        }
        if SpeechTranscriber.isAvailable, let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale)
        {
            let transcriber = SpeechTranscriber(locale: supported, preset: .progressiveTranscription)
            switch await AssetInventory.status(forModules: [transcriber]) {
            case .installed: return .available
            case .supported, .downloading: return .needsDownload
            case .unsupported: break
            @unknown default: break
            }
        }
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.supportsOnDeviceRecognition else {
            return .unsupported
        }
        switch SFSpeechRecognizer.authorizationStatus() {
        case .denied: return .denied
        case .restricted: return .restricted
        default: return .available
        }
    }

    /// Asks for microphone access. Speech recognition access is asked for only when the
    /// fallback recogniser is about to be used.
    public func requestAccess() async -> SpeechAvailability {
        await AVAudioApplication.requestRecordPermission() ? .available : .denied
    }

    /// Starts listening.
    public nonisolated func transcribe(locale: Locale) -> AsyncThrowingStream<TranscriptionEvent, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.run(locale: locale, continuation: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
                await self.stopAudio()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Stops listening; the stream ends once the last words are transcribed.
    public func finish() async {
        await stop?()
        stop = nil
    }

    // MARK: Session

    private func run(
        locale: Locale,
        continuation: AsyncThrowingStream<TranscriptionEvent, any Error>.Continuation
    ) async throws {
        guard await requestAccess() == .available else { throw SpeechError.denied }
        if SpeechTranscriber.isAvailable, let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale)
        {
            try await runAnalyzer(locale: supported, continuation: continuation)
        } else {
            try await runFallback(locale: locale, continuation: continuation)
        }
    }

    private func runAnalyzer(
        locale: Locale,
        continuation: AsyncThrowingStream<TranscriptionEvent, any Error>.Continuation
    ) async throws {
        let transcriber = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
        try await installModel(for: transcriber, continuation: continuation)

        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let context = AnalysisContext()
        context.contextualStrings[.general] = FoodVocabulary.words
        try await analyzer.setContext(context)
        let converter = ConverterBox(try await AnalyzerInputConverter.converter(compatibleWith: [transcriber]))
        let (inputs, inputBuilder) = AsyncStream.makeStream(of: AnalyzerInput.self)
        try await analyzer.start(inputSequence: inputs)

        let engine = try startAudio(
            onLevel: { continuation.yield(.level(decibels: $0)) },
            onBuffer: { buffer, time in
                for input in converter.convert(buffer, at: time) {
                    inputBuilder.yield(input)
                }
            })
        let log = log
        stop = {
            engine.stop()
            inputBuilder.finish()
            do {
                try await analyzer.finalizeAndFinishThroughEndOfInput()
            } catch {
                // An analyzer that fails to finalize never ends its results.
                log.error("Speech analyzer failed to finalize: \(error)")
                await analyzer.cancelAndFinishNow()
            }
        }
        continuation.yield(.listening)

        var finalized = AttributedString()
        do {
            try await withTaskCancellationHandler {
                for try await result in transcriber.results {
                    try Task.checkCancellation()
                    if result.isFinal {
                        finalized += result.text
                        continuation.yield(.transcript(String(finalized.characters)))
                    } else {
                        continuation.yield(.transcript(String((finalized + result.text).characters)))
                    }
                }
            } onCancel: {
                Task { await analyzer.cancelAndFinishNow() }
            }
        } catch {
            await analyzer.cancelAndFinishNow()
            throw error is CancellationError ? error : SpeechError.audioUnavailable
        }
    }

    private func installModel(
        for transcriber: SpeechTranscriber,
        continuation: AsyncThrowingStream<TranscriptionEvent, any Error>.Continuation
    ) async throws {
        guard let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) else { return }
        let progress = request.progress
        let reporter = Task {
            while !Task.isCancelled {
                continuation.yield(.downloadProgress(progress.fractionCompleted))
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
        defer { reporter.cancel() }
        do {
            try await request.downloadAndInstall()
        } catch {
            log.error("Speech model download failed: \(error)")
            throw SpeechError.modelUnavailable
        }
        continuation.yield(.downloadProgress(1))
    }

    private func runFallback(
        locale: Locale,
        continuation: AsyncThrowingStream<TranscriptionEvent, any Error>.Continuation
    ) async throws {
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.supportsOnDeviceRecognition else {
            throw SpeechError.unsupportedLocale
        }
        switch await Self.requestSpeechAuthorization() {
        case .authorized: break
        case .restricted: throw SpeechError.restricted
        default: throw SpeechError.denied
        }

        let request = RecognitionRequestBox()
        let engine = try startAudio(
            onLevel: { continuation.yield(.level(decibels: $0)) },
            onBuffer: { buffer, _ in request.append(buffer) })
        stop = {
            engine.stop()
            request.endAudio()
        }
        continuation.yield(.listening)

        let results = AsyncThrowingStream<String, any Error> { results in
            let task = RecognitionTaskBox()
            task.task = recognizer.recognitionTask(with: request.request) { @Sendable result, error in
                if let result {
                    results.yield(result.bestTranscription.formattedString)
                    if result.isFinal {
                        results.finish()
                    }
                } else if error != nil {
                    results.finish(throwing: SpeechError.audioUnavailable)
                }
            }
            results.onTermination = { _ in task.cancel() }
        }
        for try await transcript in results {
            try Task.checkCancellation()
            continuation.yield(.transcript(transcript))
        }
    }

    // MARK: Audio

    /// Starts the microphone and calls `onBuffer` on the audio thread for every buffer, and
    /// `onLevel` with the decibels of every 50 ms of it.
    private func startAudio(
        onLevel: @escaping @Sendable (Double) -> Void,
        onBuffer: @escaping @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void
    ) throws -> AudioEngineBox {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let engine = AVAudioEngine()
            let input = engine.inputNode
            try input.installAudioTap(onBus: 0, bufferSize: 2048, format: input.outputFormat(forBus: 0)) {
                buffer, time in
                let copy = AVAudioPCMBuffer(copying: buffer)
                for decibels in Self.decibels(of: copy) {
                    onLevel(decibels)
                }
                onBuffer(copy, time)
            }
            engine.prepare()
            try engine.start()
            return AudioEngineBox(engine)
        } catch {
            log.error("Microphone failed to start: \(error)")
            throw SpeechError.audioUnavailable
        }
    }

    /// The loudness of the first channel in 50 ms windows, so the waveform moves at a steady
    /// rate whatever buffer size iOS delivers.
    private static func decibels(of buffer: AVAudioPCMBuffer) -> [Double] {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return [] }
        return decibels(
            in: UnsafeBufferPointer(start: samples, count: Int(buffer.frameLength)),
            sampleRate: buffer.format.sampleRate)
    }

    /// The root mean square of each 50 ms window of `samples`, in decibels from -80 to 0.
    /// A trailing window shorter than a quarter of the length is dropped.
    static func decibels(in samples: UnsafeBufferPointer<Float>, sampleRate: Double) -> [Double] {
        let window = max(Int(sampleRate * 0.05), 1)
        return stride(from: 0, to: samples.count, by: window).compactMap { start in
            let end = min(start + window, samples.count)
            guard end - start >= max(window / 4, 1) else { return nil }
            var sum: Float = 0
            for index in start..<end {
                sum += samples[index] * samples[index]
            }
            let rms = Double((sum / Float(end - start)).squareRoot())
            guard rms > 0 else { return -80 }
            return min(max(20 * log10(rms), -80), 0)
        }
    }

    private func stopAudio() {
        stop = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private static func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in continuation.resume(returning: status) }
        }
    }
}

/// Owns the audio engine of one session. Only `stop()` is called after start, once.
private final class AudioEngineBox: @unchecked Sendable {
    private let engine: AVAudioEngine

    init(_ engine: AVAudioEngine) {
        self.engine = engine
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }
}

/// The converter is used only from the audio tap, which runs on one serial audio thread.
private final class ConverterBox: @unchecked Sendable {
    private let converter: AnalyzerInputConverter

    init(_ converter: AnalyzerInputConverter) {
        self.converter = converter
    }

    func convert(_ buffer: AVAudioPCMBuffer, at time: AVAudioTime) -> [AnalyzerInput] {
        (try? converter.convert(buffer, at: time)) ?? []
    }
}

/// The fallback's request: the audio tap appends buffers, `stop` ends the audio once.
private final class RecognitionRequestBox: @unchecked Sendable {
    let request: SFSpeechAudioBufferRecognitionRequest

    init() {
        request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.contextualStrings = FoodVocabulary.words
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        request.append(buffer)
    }

    func endAudio() {
        request.endAudio()
    }
}

/// The fallback's running task, cancelled once when the results stream ends.
private final class RecognitionTaskBox: @unchecked Sendable {
    var task: SFSpeechRecognitionTask?

    func cancel() {
        task?.cancel()
    }
}
