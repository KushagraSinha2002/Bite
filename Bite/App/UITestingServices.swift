#if DEBUG
    import BiteDomain
    import Foundation

    /// Analysis services with fixed answers, so UI tests never touch the network or depend on
    /// what Vision makes of a drawn photo. Debug builds only.
    nonisolated enum UITestingServices {
        /// The one barcode the fake product database knows: Parle-G, as recorded from Open Food Facts.
        static let knownBarcode = "8901719134845"

        /// Knows ``knownBarcode``; every other barcode is not found.
        struct ProductLookup: BiteDomain.ProductLookup {
            func product(for barcode: Barcode) async throws(AnalysisError) -> ProductRecord {
                guard barcode == Barcode(knownBarcode) else { throw .productNotFound }
                return ProductRecord(
                    barcode: barcode,
                    name: "Parle-G Biscuit",
                    facts: NutritionFacts(
                        per100: Nutrition(calories: 448, protein: 7, carbohydrates: 78.4, fat: 11.8),
                        perServing: Nutrition(calories: 67.2, protein: 1.05, carbohydrates: 11.8, fat: 1.77),
                        servingAmount: 15,
                        servingLabel: "3 biscuits (15 g)"
                    )
                )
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
