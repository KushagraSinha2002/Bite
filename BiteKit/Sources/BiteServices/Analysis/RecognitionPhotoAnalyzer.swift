import BiteDomain
import Foundation

/// Phase 2's photo stage: a draft whose items a ``PhotoRecognizing`` variant named, with
/// catalog nutrition and calibrated confidence.
public struct RecognitionPhotoAnalyzer: Sendable {
    private let recognizer: any PhotoRecognizing
    private let calibrator: ConfidenceCalibrator

    /// Creates the analyzer.
    public init(recognizer: any PhotoRecognizing, calibrator: ConfidenceCalibrator = ConfidenceCalibrator()) {
        self.recognizer = recognizer
        self.calibrator = calibrator
    }

    /// A draft for `photo` with recognised items, prepared like ``StubPhotoAnalyzer`` does.
    ///
    /// Throws ``AnalysisError/noFoodDetected`` when nothing on the photo is a catalog food.
    public func draft(for photo: DraftPhoto, source: MealSource, now: Date) async throws(AnalysisError) -> MealDraft {
        var draft = try StubPhotoAnalyzer().draft(for: photo, source: source, now: now)
        guard let prepared = draft.newPhotos.first else { throw .imageUnreadable }
        let image = try ImageDownsampler.cgImage(
            from: prepared.data, maxPixelSize: FoundationModelsPlateReader.maxPixelSize)
        let foods = try await recognizer.recognize(image)
        guard !foods.isEmpty else { throw .noFoodDetected }
        Self.fill(&draft, with: foods, calibrator: calibrator)
        return draft
    }

    static func fill(_ draft: inout MealDraft, with foods: [RecognizedFood], calibrator: ConfidenceCalibrator) {
        let items = foods.enumerated().map { position, food in
            MealItem(
                recognized: food, position: position, identity: calibrator.identityConfidence(of: food),
                portion: calibrator.portionConfidence(of: food))
        }
        draft.meal.items = items
        draft.meal.overallConfidence = overallConfidence(of: items)
        for (item, food) in zip(items, foods) {
            draft.facts[item.id] = NutritionFacts(
                per100Unit: food.food.per100Unit, per100: food.food.per100, servingAmount: food.serving.amount,
                servingLabel: food.serving.label)
        }
    }

    /// The calorie-weighted mean of each item's lower confidence, so a big uncertain item
    /// counts for more than a small one.
    static func overallConfidence(of items: [MealItem]) -> Confidence? {
        let weighted = items.compactMap { item -> (weight: Double, value: Double)? in
            guard let identity = item.identityConfidence?.value else { return nil }
            let value = min(identity, item.portionConfidence?.value ?? identity)
            return (max(item.nutrition?.calories ?? 0, 1), value)
        }
        let total = weighted.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return nil }
        return Confidence(weighted.reduce(0) { $0 + $1.weight * $1.value } / total)
    }
}
