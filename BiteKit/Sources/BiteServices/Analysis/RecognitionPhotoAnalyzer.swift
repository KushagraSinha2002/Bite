import BiteDomain
import Foundation

/// Phase 2's photo stage: a draft whose items a ``PhotoRecognizing`` variant named, with
/// catalog nutrition and calibrated confidence.
public struct RecognitionPhotoAnalyzer: Sendable {
    private let recognizer: any PhotoRecognizing
    private let calibrator: ConfidenceCalibrator
    private let secondLook: (any SecondLooking)?

    /// Creates the analyzer. `secondLook` is asked about photos with low overall confidence.
    public init(
        recognizer: any PhotoRecognizing, calibrator: ConfidenceCalibrator = ConfidenceCalibrator(),
        secondLook: (any SecondLooking)? = nil
    ) {
        self.recognizer = recognizer
        self.calibrator = calibrator
        self.secondLook = secondLook
    }

    /// A draft for `photo` with recognised items, prepared like ``StubPhotoAnalyzer`` does.
    ///
    /// Throws ``AnalysisError/noFoodDetected`` when nothing on the photo is a catalog food.
    /// A LiDAR depth map in the original photo sets the portion of a single food. When overall
    /// confidence is low, the second look's names and counts are merged in.
    public func draft(for photo: DraftPhoto, source: MealSource, now: Date) async throws(AnalysisError) -> MealDraft {
        async let volume = Self.volume(in: photo.data)
        var draft = try StubPhotoAnalyzer().draft(for: photo, source: source, now: now)
        guard let prepared = draft.newPhotos.first else { throw .imageUnreadable }
        let image = try ImageDownsampler.cgImage(
            from: prepared.data, maxPixelSize: FoundationModelsPlateReader.maxPixelSize)
        var foods = try await recognizer.recognize(image)
        guard !foods.isEmpty else { throw .noFoodDetected }
        if let volume = await volume {
            foods = DepthPortion.apply(volume: volume, to: foods)
        }
        Self.fill(&draft, with: foods, calibrator: calibrator)
        guard let secondLook, draft.meal.overallConfidence?.level == .low else { return draft }
        switch await secondLook.secondLook(at: image) {
        case .foods(let named) where !named.isEmpty:
            let merged = Self.merge(named, into: foods, calibrator: calibrator)
            Self.fill(&draft, with: merged, calibrator: calibrator)
            let namedIDs = Set(named.map(\.food.id))
            let checked = zip(draft.meal.items, merged).filter { namedIDs.contains($1.food.id) }.map(\.0.id)
            draft.recognition?.cloudCheck = .checked(Set(checked))
        case .limitReached:
            draft.recognition?.cloudCheck = .limitReached
        case .foods, .unavailable:
            break
        }
        return draft
    }

    /// `foods` with a second look's names and counts: a food both name keeps the more
    /// confident identity, and takes the count when the device didn't measure or count it.
    /// Foods only the second look named are added.
    static func merge(
        _ named: [RecognizedFood], into foods: [RecognizedFood], calibrator: ConfidenceCalibrator
    ) -> [RecognizedFood] {
        var merged = foods
        for food in named {
            guard let index = merged.firstIndex(where: { $0.food.id == food.food.id }) else {
                merged.append(food)
                continue
            }
            if calibrator.identityConfidence(of: food) > calibrator.identityConfidence(of: merged[index]) {
                merged[index].identityScore = food.identityScore
                merged[index].recognizer = food.recognizer
            }
            if food.portionSource == .count, merged[index].portionSource != .depth,
                merged[index].portionSource != .count
            {
                merged[index].servings = food.servings
                merged[index].serving = food.serving
                merged[index].portionSource = .count
            }
        }
        return merged
    }

    /// Millilitres of food in `photo`'s depth map. Downsampling drops the map, so this reads
    /// the original.
    private static func volume(in photo: Data) async -> Double? {
        DepthMap.read(from: photo)?.volumeAboveTable()
    }

    static func fill(_ draft: inout MealDraft, with foods: [RecognizedFood], calibrator: ConfidenceCalibrator) {
        let items = foods.enumerated().map { position, food in
            MealItem(
                recognized: food, position: position, identity: calibrator.identityConfidence(of: food),
                portion: calibrator.portionConfidence(of: food))
        }
        draft.meal.items = items
        draft.meal.name = Meal.recognisedName(of: items)
        draft.meal.overallConfidence = Meal.overallConfidence(of: items)
        var recognition = DraftRecognition(suggestsAnotherAngle: suggestsAnotherAngle(items: items, foods: foods))
        for (item, food) in zip(items, foods) {
            draft.facts[item.id] = NutritionFacts(
                per100Unit: food.food.per100Unit, per100: food.food.per100, servingAmount: food.serving.amount,
                servingLabel: food.serving.label)
            recognition.regions[item.id] = food.region
        }
        draft.recognition = recognition
    }

    /// Whether another angle could help (REC-5): some food is hard to name, or its portion is
    /// a guess that depth didn't measure. A second view shows a plate's height and hidden sides.
    static func suggestsAnotherAngle(items: [MealItem], foods: [RecognizedFood]) -> Bool {
        zip(items, foods).contains { item, food in
            item.identityConfidence?.level == .low
                || (item.portionConfidence?.level == .low && food.portionSource != .depth)
        }
    }
}

/// Turns a measured volume into a portion.
enum DepthPortion {
    /// Grams per measured millilitre. The volume above the table includes bowl walls and the
    /// air in a heap, so this is under 1; the benchmark refits it (ADR-009).
    static let fillFactor = 0.8
    /// Servings outside this range mean the measurement caught something else.
    static let plausibleServings = 0.25...5.0

    /// `foods` with the portion of a single uncounted food set from `volume` millilitres.
    /// Depth can't tell several foods apart, and a count beats a volume.
    static func apply(volume: Double, to foods: [RecognizedFood]) -> [RecognizedFood] {
        guard foods.count == 1, var food = foods.first, food.portionSource != .count else { return foods }
        let servings = (volume * fillFactor / food.serving.amount * 4).rounded() / 4
        guard plausibleServings.contains(servings) else { return foods }
        food.servings = servings
        food.portionSource = .depth
        return [food]
    }
}
