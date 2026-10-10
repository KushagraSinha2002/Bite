import Foundation

/// Whether on-device transcription can run for a locale.
public enum SpeechAvailability: Hashable, Sendable {
    /// Ready to transcribe.
    case available
    /// Supported, but the on-device model must be downloaded first.
    case needsDownload
    /// The locale has no on-device model.
    case unsupported
    /// The user denied microphone or speech recognition access.
    case denied
    /// Access is blocked by parental controls or device management.
    case restricted
}

/// Something that happened during a transcription.
public enum TranscriptionEvent: Hashable, Sendable {
    /// The on-device model is downloading; the value runs from 0 to 1.
    case downloadProgress(Double)
    /// Recording has started.
    case listening
    /// How loud the microphone input is, in decibels from -80 (silence) to 0 (full scale).
    case level(decibels: Double)
    /// The best transcript so far, replacing any earlier one.
    case transcript(String)
}

/// Why transcription stopped early.
public enum SpeechError: Error, Hashable, Sendable {
    /// The user denied microphone or speech recognition access.
    case denied
    /// Access is blocked by parental controls or device management.
    case restricted
    /// The locale has no on-device model.
    case unsupportedLocale
    /// The model could not be downloaded, usually because the device is offline.
    case modelUnavailable
    /// The microphone could not be started, for example during a phone call.
    case audioUnavailable
}

/// Transcribes speech on-device (PRD CAP-4). Audio is never written to disk.
public protocol SpeechTranscribing: Sendable {
    /// Whether transcription can run for `locale` right now.
    func availability(for locale: Locale) async -> SpeechAvailability

    /// Asks for microphone and speech access if needed and reports the result.
    func requestAccess() async -> SpeechAvailability

    /// Starts listening. The stream ends after ``finish()`` once the last words are
    /// transcribed, or throws a ``SpeechError``. Cancelling the consuming task stops at once.
    func transcribe(locale: Locale) -> AsyncThrowingStream<TranscriptionEvent, any Error>

    /// Stops listening and lets the current transcription finish.
    func finish() async
}
