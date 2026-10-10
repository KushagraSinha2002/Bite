import BiteDomain
import Foundation

/// What a recognizer said about a benchmark meal, reduced to what the benchmark scores.
public struct MealPrediction: Hashable, Sendable, Codable {
    /// One predicted food.
    public struct Item: Hashable, Sendable, Codable {
        /// The name as predicted.
        public var name: String
        /// The catalog food it resolves to, if any.
        public var foodID: String?
        /// The predicted weight, when the portion can be turned into grams.
        public var grams: Double?
        /// The identity confidence, 0 to 1, if the recognizer gave one.
        public var confidence: Double?

        /// Creates an item.
        public init(name: String, foodID: String? = nil, grams: Double? = nil, confidence: Double? = nil) {
            self.name = name
            self.foodID = foodID
            self.grams = grams
            self.confidence = confidence
        }
    }

    /// The predicted foods.
    public var items: [Item]
    /// The predicted energy of the whole meal, or `nil` when some item has no values.
    public var calories: Double?
    /// How long the recognizer took, in seconds.
    public var latency: TimeInterval

    /// Creates a prediction.
    public init(items: [Item], calories: Double?, latency: TimeInterval) {
        self.items = items
        self.calories = calories
        self.latency = latency
    }

    /// The prediction in an analyzer's draft, with names resolved against `catalog`.
    public init(draft: MealDraft, latency: TimeInterval, catalog: FoodCatalog) {
        var calories: Double? = 0
        items = draft.meal.items.map { item in
            let food = catalog.match(item.name)?.food
            let grams = food.flatMap { Self.grams(of: item.portion, food: $0) } ?? Self.grams(of: item.portion)
            let energy =
                item.nutrition?.calories
                ?? grams.flatMap { grams in
                    food.map { $0.nutrition(amount: $0.amount(grams: grams)).calories }
                }
            calories = energy.flatMap { energy in calories.map { $0 + energy } }
            return Item(name: item.name, foodID: food?.id, grams: grams, confidence: item.identityConfidence?.value)
        }
        self.calories = draft.meal.items.isEmpty ? nil : calories
        self.latency = latency
    }

    /// A benchmark meal's weighed truth, as a perfect prediction. Items without a `foodID`
    /// are resolved by name; `calories` is `nil` when any item isn't in `catalog`.
    public init(reference meal: BenchmarkMeal, catalog: FoodCatalog) {
        var resolved = meal
        for index in resolved.items.indices where resolved.items[index].foodID == nil {
            resolved.items[index].foodID = catalog.match(resolved.items[index].name)?.food.id
        }
        items = resolved.items.map { Item(name: $0.name, foodID: $0.foodID, grams: $0.grams) }
        calories = resolved.referenceNutrition(in: catalog.foodsByID)?.calories
        latency = 0
    }

    private static func grams(of portion: Portion) -> Double? {
        portion.unit == .gram || portion.unit == .milliliter ? portion.amount : nil
    }

    private static func grams(of portion: Portion, food: Food) -> Double? {
        switch portion.unit {
        case .gram:
            return portion.amount
        case .milliliter:
            return portion.amount.map { $0 * food.density }
        case .serving:
            let label = FoodCatalog.normalized(portion.baseLabel)
            let serving = food.servings.first { FoodCatalog.normalized($0.label) == label } ?? food.typicalServing
            let amount = (portion.amount ?? 1) * serving.amount
            return food.per100Unit == .milliliter ? amount * food.density : amount
        }
    }
}

/// How well one prediction matches a benchmark meal's weighed truth.
public struct BenchmarkScore: Hashable, Sendable, Codable {
    /// A predicted food's stated confidence and whether it was on the plate, for fitting
    /// confidence calibration.
    public struct CalibrationPoint: Hashable, Sendable, Codable {
        /// The recognizer's identity confidence, 0 to 1.
        public var confidence: Double
        /// Whether the food was on the plate.
        public var isCorrect: Bool
    }

    /// The share of weighed foods the prediction named, 0 to 1.
    public var identityRecall: Double
    /// The share of predicted foods that were on the plate, 0 to 1.
    public var identityPrecision: Double
    /// `|predicted - weighed| / weighed` for the meal's energy, or `nil` when either is unknown.
    public var calorieError: Double?
    /// The mean `|predicted - weighed| / weighed` grams over correctly named foods.
    public var portionError: Double?
    /// The recognizer's latency in seconds.
    public var latency: TimeInterval
    /// One point per predicted food that has a confidence.
    public var calibrationPoints: [CalibrationPoint]

    /// Scores `prediction` against `reference`. Foods match by catalog id, or by normalised
    /// name when either side isn't in the catalog; each reference food matches at most once.
    public init(prediction: MealPrediction, reference: MealPrediction) {
        var unmatched = Array(prediction.items.indices)
        var correct: Set<Int> = []
        var portionErrors: [Double] = []
        for truth in reference.items {
            guard let position = unmatched.firstIndex(where: { Self.key(prediction.items[$0]) == Self.key(truth) })
            else { continue }
            let index = unmatched.remove(at: position)
            correct.insert(index)
            if let grams = prediction.items[index].grams, let weighed = truth.grams, weighed > 0 {
                portionErrors.append(abs(grams - weighed) / weighed)
            }
        }
        let matched = correct.count
        calibrationPoints = prediction.items.indices.compactMap { index in
            prediction.items[index].confidence.map {
                CalibrationPoint(confidence: $0, isCorrect: correct.contains(index))
            }
        }
        identityRecall = reference.items.isEmpty ? 0 : Double(matched) / Double(reference.items.count)
        identityPrecision = prediction.items.isEmpty ? 0 : Double(matched) / Double(prediction.items.count)
        if let predicted = prediction.calories, let weighed = reference.calories, weighed > 0 {
            calorieError = abs(predicted - weighed) / weighed
        }
        portionError = portionErrors.isEmpty ? nil : portionErrors.reduce(0, +) / Double(portionErrors.count)
        latency = prediction.latency
    }

    private static func key(_ item: MealPrediction.Item) -> String {
        item.foodID ?? FoodCatalog.normalized(item.name)
    }
}

/// Summary statistics for benchmark reports.
public enum BenchmarkStatistics {
    /// The nearest-rank percentile `p` (0 to 100) of `values`, or `nil` when empty.
    public static func percentile(_ p: Double, of values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let rank = Int((p / 100 * Double(sorted.count)).rounded(.up))
        return sorted[min(max(rank, 1), sorted.count) - 1]
    }

    /// The arithmetic mean of `values`, or `nil` when empty.
    public static func mean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}
