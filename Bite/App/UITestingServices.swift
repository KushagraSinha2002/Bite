#if DEBUG
    import BiteDomain
    import Foundation

    /// Analysis services with fixed answers, so UI tests never touch the network or depend on
    /// what Vision makes of a drawn photo. Debug builds only.
    nonisolated enum UITestingServices {
        /// The one barcode the fake product database knows: Parle-G, as recorded from Open Food Facts.
        static let knownBarcode = "8901719134845"

        static let knownProductName = "Parle-G Biscuit"
        static let knownFacts = NutritionFacts(
            per100: Nutrition(calories: 448, protein: 7, carbohydrates: 78.4, fat: 11.8),
            perServing: Nutrition(calories: 67.2, protein: 1.05, carbohydrates: 11.8, fat: 1.77),
            servingAmount: 15,
            servingLabel: "3 biscuits (15 g)"
        )

        /// Knows ``knownBarcode``; every other barcode is not found. When `isOffline`, every
        /// lookup fails as it does without a connection.
        struct ProductLookup: BiteDomain.ProductLookup {
            var isOffline = false

            func product(for barcode: Barcode) async throws(AnalysisError) -> ProductRecord {
                guard !isOffline else { throw .offline }
                guard barcode == Barcode(knownBarcode) else { throw .productNotFound }
                return ProductRecord(barcode: barcode, name: knownProductName, facts: knownFacts)
            }
        }

        /// A meal of one ``knownBarcode`` serving, logged from the database a day before `now`.
        static func scannedProductMeal(now: Date) -> Meal {
            let date = now.addingTimeInterval(-24 * 60 * 60)
            let (portion, nutrition) = knownFacts.defaultPortion()
            let item = MealItem(
                name: knownProductName,
                portion: portion,
                nutrition: nutrition,
                estimatedNutrition: nutrition,
                provenance: .database,
                barcode: Barcode(knownBarcode)
            )
            return Meal(
                loggedAt: date, name: knownProductName, source: .barcode, items: [item], createdAt: date,
                updatedAt: date)
        }

        /// Hears `transcript` as soon as listening starts and stops when asked.
        actor SpeechTranscriber: SpeechTranscribing {
            let transcript: String
            private var continuation: AsyncThrowingStream<TranscriptionEvent, any Error>.Continuation?

            init(transcript: String) {
                self.transcript = transcript
            }

            func availability(for locale: Locale) -> SpeechAvailability { .available }

            func requestAccess() -> SpeechAvailability { .available }

            nonisolated func transcribe(locale: Locale) -> AsyncThrowingStream<TranscriptionEvent, any Error> {
                let (stream, continuation) = AsyncThrowingStream.makeStream(of: TranscriptionEvent.self)
                Task { await start(continuation) }
                return stream
            }

            func finish() {
                continuation?.finish()
                continuation = nil
            }

            private func start(_ continuation: AsyncThrowingStream<TranscriptionEvent, any Error>.Continuation) {
                continuation.yield(.listening)
                for decibels in [-40.0, -20, -12, -25] {
                    continuation.yield(.level(decibels: decibels))
                }
                continuation.yield(.transcript(transcript))
                self.continuation = continuation
            }
        }

        /// Reads every photo as the same glucose-biscuit label.
        struct LabelReader: NutritionLabelReading {
            func readLabel(_ imageData: Data) async throws(AnalysisError) -> LabelReading {
                LabelReading(
                    facts: NutritionFacts(
                        per100: Nutrition(calories: 454, protein: 6.9, carbohydrates: 77, fat: 13),
                        perServing: Nutrition(calories: 85, protein: 1.3, carbohydrates: 14.4, fat: 2.4),
                        servingAmount: 18.8,
                        servingLabel: "Per serve (18.8 g)"
                    )
                )
            }
        }

        /// Fails every analysis with `error`.
        struct FailingAnalyzer: MealAnalyzing {
            let error: AnalysisError

            func analyze(_ input: MealInput) async throws(AnalysisError) -> MealDraft {
                try? await Task.sleep(for: .milliseconds(300))
                throw error
            }
        }

        /// The error named by ``LaunchArgument/analysisFailure``, such as `imageUnreadable`.
        @MainActor static func analysisFailure(in arguments: [String] = ProcessInfo.processInfo.arguments)
            -> AnalysisError?
        {
            guard let name = LaunchArgument.value(after: LaunchArgument.analysisFailure, in: arguments) else {
                return nil
            }
            return AnalysisError.allCases.first { String(describing: $0) == name }
        }
    }
#endif
