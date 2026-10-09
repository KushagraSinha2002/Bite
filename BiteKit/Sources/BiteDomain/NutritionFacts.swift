import Foundation

/// Nutrition as printed on a pack or stored in a product database.
///
/// Packs give values per 100 g (or 100 ml), per serving, or both. Fields the source did
/// not provide are listed in ``missingFields`` and are never guessed.
public struct NutritionFacts: Hashable, Sendable, Codable {
    /// Whether the per-100 values are per 100 grams or per 100 millilitres.
    public var per100Unit: Portion.Unit
    /// Values per 100 g or 100 ml, if given.
    public var per100: Nutrition?
    /// Values per serving, if given.
    public var perServing: Nutrition?
    /// The serving size in ``per100Unit``, for example 30 for "Serving size 30 g".
    public var servingAmount: Double?
    /// The serving as printed, for example "1 biscuit (12 g)".
    public var servingLabel: String
    /// Fields the source did not provide. Their values are zero and should be checked.
    public var missingFields: Set<Nutrition.Field>

    /// Creates nutrition facts.
    public init(
        per100Unit: Portion.Unit = .gram,
        per100: Nutrition? = nil,
        perServing: Nutrition? = nil,
        servingAmount: Double? = nil,
        servingLabel: String = "",
        missingFields: Set<Nutrition.Field> = []
    ) {
        self.per100Unit = per100Unit == .milliliter ? .milliliter : .gram
        self.per100 = per100
        self.perServing = perServing
        self.servingAmount = servingAmount.flatMap { $0 > 0 ? $0 : nil }
        self.servingLabel = servingLabel
        self.missingFields = missingFields
    }

    /// Whether the facts contain any values at all.
    public var hasValues: Bool {
        per100 != nil || perServing != nil
    }

    /// The nutrition of `servings` servings, or `nil` if the serving can't be worked out.
    public func nutrition(servings: Double) -> Nutrition? {
        if let perServing {
            return perServing.scaled(by: servings)
        }
        if let per100, let servingAmount {
            return per100.scaled(by: servingAmount / 100 * servings)
        }
        return nil
    }

    /// The nutrition of `amount` grams or millilitres, or `nil` if it can't be worked out.
    public func nutrition(amount: Double) -> Nutrition? {
        if let per100 {
            return per100.scaled(by: amount / 100)
        }
        if let perServing, let servingAmount {
            return perServing.scaled(by: amount / servingAmount)
        }
        return nil
    }

    /// The portion and nutrition for a first draft: one serving when the serving is
    /// known, otherwise 100 g or ml.
    public func defaultPortion() -> (portion: Portion, nutrition: Nutrition?) {
        if perServing != nil || servingAmount != nil, let nutrition = nutrition(servings: 1) {
            return (Portion(amount: 1, unit: .serving, label: servingLabel), nutrition)
        }
        return (Portion(amount: 100, unit: per100Unit), nutrition(amount: 100))
    }
}

/// An Atwater plausibility check: do the calories roughly match the macros?
///
/// Uses 4 kcal per gram of protein and carbohydrate and 9 kcal per gram of fat.
/// Fibre, alcohol and rounding cause small differences, so values within 25% or 40 kcal
/// pass. A failed check is a warning, never a reason to block saving.
public enum NutritionCheck {
    /// The result of a check.
    public enum Outcome: Hashable, Sendable {
        /// Calories and macros agree.
        case plausible
        /// Calories and macros disagree; `expectedCalories` is what the macros imply.
        case doesNotAddUp(expectedCalories: Double)
    }

    /// Relative tolerance.
    public static let relativeTolerance = 0.25
    /// Absolute tolerance in kilocalories, which dominates for small portions.
    public static let absoluteTolerance = 40.0

    /// Checks `nutrition`.
    public static func check(_ nutrition: Nutrition) -> Outcome {
        let expected = 4 * nutrition.protein + 4 * nutrition.carbohydrates + 9 * nutrition.fat
        let difference = abs(nutrition.calories - expected)
        let tolerance = max(relativeTolerance * max(nutrition.calories, expected), absoluteTolerance)
        return difference <= tolerance ? .plausible : .doesNotAddUp(expectedCalories: expected)
    }
}
