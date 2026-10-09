import BiteDomain
import Foundation

/// A ``ProductLookup`` that answers from a dictionary and counts calls.
public actor FakeProductLookup: ProductLookup {
    private var results: [Barcode: Result<ProductRecord, AnalysisError>]

    /// Barcodes looked up, in call order.
    public private(set) var requestedBarcodes: [Barcode] = []

    /// Creates a lookup. Barcodes not in `results` are not found.
    public init(results: [Barcode: Result<ProductRecord, AnalysisError>] = [:]) {
        self.results = results
    }

    /// Sets the answer for `barcode`.
    public func setResult(_ result: Result<ProductRecord, AnalysisError>, for barcode: Barcode) {
        results[barcode] = result
    }

    /// The configured answer, or ``AnalysisError/productNotFound``.
    public func product(for barcode: Barcode) throws(AnalysisError) -> ProductRecord {
        requestedBarcodes.append(barcode)
        guard let result = results[barcode] else { throw .productNotFound }
        return try result.get()
    }
}

/// A ``NutritionLabelReading`` that returns a fixed result.
public actor FakeLabelReader: NutritionLabelReading {
    private let result: Result<LabelReading, AnalysisError>

    /// How many labels were read.
    public private(set) var readCount = 0

    /// Creates a reader that always returns `result`.
    public init(result: Result<LabelReading, AnalysisError>) {
        self.result = result
    }

    /// The configured result.
    public func readLabel(_ imageData: Data) throws(AnalysisError) -> LabelReading {
        readCount += 1
        return try result.get()
    }
}

/// A ``MealAnalyzing`` driven by a closure.
public struct FakeMealAnalyzer: MealAnalyzing {
    private let handler: @Sendable (MealInput) async throws(AnalysisError) -> MealDraft

    /// Creates an analyzer that answers with `handler`.
    public init(handler: @escaping @Sendable (MealInput) async throws(AnalysisError) -> MealDraft) {
        self.handler = handler
    }

    /// An analyzer that always fails with `error`.
    public static func failing(_ error: AnalysisError) -> FakeMealAnalyzer {
        FakeMealAnalyzer { _ throws(AnalysisError) in throw error }
    }

    /// Calls the handler.
    public func analyze(_ input: MealInput) async throws(AnalysisError) -> MealDraft {
        try await handler(input)
    }
}

/// A ``SpeechTranscribing`` that plays back scripted events.
public actor FakeSpeechTranscriber: SpeechTranscribing {
    private let availabilityResult: SpeechAvailability
    private let events: [TranscriptionEvent]
    private let failure: SpeechError?
    private let ignoresFinish: Bool
    private var continuation: AsyncThrowingStream<TranscriptionEvent, any Error>.Continuation?

    /// Creates a transcriber that emits `events`, then waits for ``finish()``, or never
    /// ends when `ignoresFinish` is set, like a recogniser that hangs.
    public init(
        availability: SpeechAvailability = .available,
        events: [TranscriptionEvent] = [],
        failure: SpeechError? = nil,
        ignoresFinish: Bool = false
    ) {
        availabilityResult = availability
        self.events = events
        self.failure = failure
        self.ignoresFinish = ignoresFinish
    }

    /// The configured availability.
    public func availability(for locale: Locale) -> SpeechAvailability {
        availabilityResult
    }

    /// The configured availability.
    public func requestAccess() -> SpeechAvailability {
        availabilityResult
    }

    /// Emits the scripted events, or the scripted failure.
    public nonisolated func transcribe(locale: Locale) -> AsyncThrowingStream<TranscriptionEvent, any Error> {
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: TranscriptionEvent.self)
        Task { await self.start(continuation) }
        return stream
    }

    /// Ends the stream.
    public func finish() {
        guard !ignoresFinish else { return }
        continuation?.finish()
        continuation = nil
    }

    private func start(_ continuation: AsyncThrowingStream<TranscriptionEvent, any Error>.Continuation) {
        if let failure {
            continuation.finish(throwing: failure)
            return
        }
        for event in events {
            continuation.yield(event)
        }
        self.continuation = continuation
    }
}
