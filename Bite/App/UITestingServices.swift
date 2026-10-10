#if DEBUG
    import BiteDomain
    import BiteServices
    import CoreGraphics
    import Foundation
    import Synchronization

    /// Analysis services with fixed answers, so UI tests never touch the network or depend on
    /// what Vision or Foundation Models make of a drawn photo. Debug builds only.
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

        /// Recognises every photo as a scenario's foods, with raw scores as confidence.
        final class PhotoRecognizer: PhotoRecognizing {
            enum Scenario: String {
                /// Roti (counted, sure), dal (in a katori, fairly sure) and rice (a guess):
                /// the selection step, badges and "least sure about the rice".
                case plate
                /// One katori of dal measured by depth: grams shown, nothing to confirm.
                case sure
                /// Rice Bite can barely name: the low-confidence confirmation and another
                /// angle, which the second photo answers with a depth-measured portion.
                case unsure
            }

            private let scenario: Scenario
            private let catalog: FoodCatalog
            private let photos = Mutex(0)

            init(scenario: Scenario, catalog: FoodCatalog) {
                self.scenario = scenario
                self.catalog = catalog
            }

            func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] {
                try? await Task.sleep(for: .milliseconds(300))
                let photo = photos.withLock { count in
                    count += 1
                    return count
                }
                switch scenario {
                case .plate:
                    return [
                        food("roti", servings: 2, source: .count, score: 0.92, region: (0.08, 0.15, 0.4, 0.35)),
                        food("dal", source: .container, score: 0.72, region: (0.55, 0.2, 0.35, 0.35)),
                        food("rice", source: .typical, score: 0.45, region: (0.25, 0.55, 0.5, 0.35)),
                    ]
                case .sure:
                    return [food("dal", servings: 1, source: .depth, score: 0.9, region: (0.3, 0.3, 0.4, 0.4))]
                case .unsure:
                    let source: RecognizedFood.PortionSource = photo == 1 ? .typical : .depth
                    return [food("rice", source: source, score: photo == 1 ? 0.3 : 0.85, region: (0.3, 0.3, 0.4, 0.4))]
                }
            }

            private func food(
                _ id: String, servings: Double = 1, source: RecognizedFood.PortionSource, score: Double,
                region: (x: Double, y: Double, width: Double, height: Double)
            ) -> RecognizedFood {
                guard let food = catalog.food(id: id) else { preconditionFailure("\(id) is in the catalog") }
                let serving =
                    source == .container
                    ? food.servings.first { $0.label.contains("katori") } ?? food.typicalServing : food.typicalServing
                return RecognizedFood(
                    food: food, servings: servings, serving: serving, portionSource: source, identityScore: score,
                    recognizer: .onDeviceModel,
                    region: DraftRecognition.Box(x: region.x, y: region.y, width: region.width, height: region.height))
            }
        }

        /// Private Cloud Compute, once the user opts in: names rice with certainty, or has
        /// reached today's limit.
        struct SecondLook: SecondLooking {
            enum Answer: String {
                case checked
                case limit
            }

            let answer: Answer
            let catalog: FoodCatalog
            let isOptedIn: @Sendable () -> Bool

            func secondLook(at image: CGImage) async -> SecondLookResult {
                guard isOptedIn() else { return .unavailable }
                switch answer {
                case .checked:
                    guard let rice = catalog.food(id: "rice") else { return .unavailable }
                    return .foods([
                        RecognizedFood(
                            food: rice, servings: 1, serving: rice.typicalServing, portionSource: .typical,
                            identityScore: 0.9, recognizer: .privateCloudCompute)
                    ])
                case .limit:
                    return .limitReached
                }
            }
        }

        /// The second look for ``LaunchArgument/fakePrivateCloudCompute``, if given.
        @MainActor static func secondLook(
            catalog: FoodCatalog?, isOptedIn: @escaping @Sendable () -> Bool,
            in arguments: [String] = ProcessInfo.processInfo.arguments
        ) -> SecondLook? {
            guard let catalog,
                let name = LaunchArgument.value(after: LaunchArgument.fakePrivateCloudCompute, in: arguments),
                let answer = SecondLook.Answer(rawValue: name)
            else { return nil }
            return SecondLook(answer: answer, catalog: catalog, isOptedIn: isOptedIn)
        }

        /// The recognizer for ``LaunchArgument/fakeRecognition``, if given.
        @MainActor static func photoRecognizer(
            catalog: FoodCatalog?, in arguments: [String] = ProcessInfo.processInfo.arguments
        ) -> PhotoRecognizer? {
            guard let catalog, let name = LaunchArgument.value(after: LaunchArgument.fakeRecognition, in: arguments),
                let scenario = PhotoRecognizer.Scenario(rawValue: name)
            else { return nil }
            return PhotoRecognizer(scenario: scenario, catalog: catalog)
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
