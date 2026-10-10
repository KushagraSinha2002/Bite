import BiteDomain
import Foundation

/// The app's ``MealAnalyzing``: routes each input to its stage.
///
/// | Input | Stage |
/// |---|---|
/// | Photo | a ``PhotoRecognizing`` through ``RecognitionPhotoAnalyzer``; without one, or when it's unavailable, ``StubPhotoAnalyzer``: the photo, no items |
/// | Text, voice | a ``DescriptionParsing``, then catalog values when a ``FoodCatalog`` is given |
/// | Barcode | local history, then ``ProductLookup`` |
/// | Label | ``NutritionLabelReading`` |
public struct LiveMealAnalyzer: MealAnalyzing {
    private let mealStore: any MealStoring
    private let productLookup: any ProductLookup
    private let labelReader: any NutritionLabelReading
    private let descriptionParser: any DescriptionParsing
    private let catalog: FoodCatalog?
    private let photoRecognizer: (any PhotoRecognizing)?
    private let calibrator: ConfidenceCalibrator
    private let secondLook: (any SecondLooking)?
    private let now: @Sendable () -> Date

    /// Creates the analyzer.
    ///
    /// - Parameters:
    ///   - mealStore: Barcode history, so a product logged before works offline.
    ///   - productLookup: The product database.
    ///   - labelReader: Reads nutrition label photos.
    ///   - descriptionParser: Splits typed and spoken descriptions into items.
    ///   - catalog: Gives described items values; without it they have none.
    ///   - photoRecognizer: Names the foods in photos.
    ///   - calibrator: Turns recognizer scores into confidence.
    ///   - secondLook: Looks again at photos with low overall confidence, after the user opts in.
    ///   - now: The clock for new meals.
    public init(
        mealStore: any MealStoring,
        productLookup: any ProductLookup,
        labelReader: any NutritionLabelReading,
        descriptionParser: any DescriptionParsing = DeterministicDescriptionParser(),
        catalog: FoodCatalog? = nil,
        photoRecognizer: (any PhotoRecognizing)? = nil,
        calibrator: ConfidenceCalibrator = ConfidenceCalibrator(),
        secondLook: (any SecondLooking)? = nil,
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.mealStore = mealStore
        self.productLookup = productLookup
        self.labelReader = labelReader
        self.descriptionParser = descriptionParser
        self.catalog = catalog
        self.photoRecognizer = photoRecognizer
        self.calibrator = calibrator
        self.secondLook = secondLook
        self.now = now
    }

    /// Analyses `input`.
    public func analyze(_ input: MealInput) async throws(AnalysisError) -> MealDraft {
        try checkCancellation()
        let draft: MealDraft
        switch input {
        case .photo(let photo, let source):
            draft = try await photoDraft(photo, source: source)
        case .text(let text):
            draft = try await describedDraft(text, source: .text)
        case .voice(let text):
            draft = try await describedDraft(text, source: .voice)
        case .barcode(let barcode):
            draft = try await barcodeDraft(barcode)
        case .label(let imageData, let barcode):
            let reading = try await labelReader.readLabel(imageData)
            draft = factsDraft(name: "", facts: reading.facts, provenance: .label, source: .label, barcode: barcode)
        }
        try checkCancellation()
        return draft
    }

    /// Gets the photo recognizer ready.
    public func prewarm() {
        photoRecognizer?.prewarm()
    }

    // MARK: Stages

    private func photoDraft(_ photo: DraftPhoto, source: MealSource) async throws(AnalysisError) -> MealDraft {
        let date = now()
        if let photoRecognizer {
            do {
                return try await RecognitionPhotoAnalyzer(
                    recognizer: photoRecognizer, calibrator: calibrator, secondLook: secondLook
                ).draft(for: photo, source: source, now: date)
            } catch .serviceUnavailable {}
        }
        return try StubPhotoAnalyzer().draft(for: photo, source: source, now: date)
    }

    private func describedDraft(_ text: String, source: MealSource) async throws(AnalysisError) -> MealDraft {
        var items = await descriptionParser.items(from: text)
        guard !items.isEmpty else { throw .noFoodDetected }
        var facts: [MealItem.ID: NutritionFacts] = [:]
        if let catalog {
            for index in items.indices {
                guard let resolved = catalog.resolve(items[index]) else { continue }
                items[index] = resolved.item
                facts[resolved.item.id] = resolved.facts
            }
        }
        let date = now()
        let name = items.map(\.name).formatted(.list(type: .and))
        var meal = Meal(loggedAt: date, name: name, source: source, items: items, createdAt: date, updatedAt: date)
        meal.overallConfidence = Meal.overallConfidence(of: items)
        return MealDraft(meal: meal, facts: facts)
    }

    private func barcodeDraft(_ barcode: Barcode) async throws(AnalysisError) -> MealDraft {
        if let remembered = try? await mealStore.latestItem(withBarcode: barcode) {
            let item = MealItem(
                name: remembered.name,
                portion: remembered.portion,
                nutrition: remembered.nutrition,
                estimatedNutrition: remembered.estimatedNutrition,
                provenance: remembered.provenance,
                barcode: barcode
            )
            let date = now()
            let meal = Meal(
                loggedAt: date, name: item.name, source: .barcode, items: [item], createdAt: date, updatedAt: date)
            return MealDraft(meal: meal)
        }
        let product = try await productLookup.product(for: barcode)
        guard product.facts.hasValues else { throw .productHasNoValues }
        return factsDraft(
            name: product.displayName, facts: product.facts, provenance: .database, source: .barcode, barcode: barcode)
    }

    /// One item with the default portion of `facts`, keeping the facts for rescaling.
    private func factsDraft(
        name: String,
        facts: NutritionFacts,
        provenance: Provenance,
        source: MealSource,
        barcode: Barcode?
    ) -> MealDraft {
        let (portion, nutrition) = facts.defaultPortion()
        let item = MealItem(
            name: name,
            portion: portion,
            nutrition: nutrition,
            estimatedNutrition: nutrition,
            provenance: provenance,
            barcode: barcode
        )
        let date = now()
        let meal = Meal(
            loggedAt: date, name: name.isEmpty ? nil : name, source: source, items: [item], createdAt: date,
            updatedAt: date)
        return MealDraft(meal: meal, facts: [item.id: facts])
    }

    private func checkCancellation() throws(AnalysisError) {
        if Task.isCancelled {
            throw .cancelled
        }
    }
}
