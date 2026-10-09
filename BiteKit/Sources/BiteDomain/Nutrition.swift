import Foundation

/// Energy and macronutrients for a food item or a whole meal.
///
/// Bite tracks calories and the three macronutrients only (MVP scope).
/// Values are never negative; initializers clamp negative input to zero.
public struct Nutrition: Hashable, Sendable, Codable {
    /// One of the tracked values.
    public enum Field: String, Sendable, Codable, CaseIterable {
        /// Energy in kilocalories.
        case calories
        /// Protein in grams.
        case protein
        /// Carbohydrates in grams.
        case carbohydrates
        /// Fat in grams.
        case fat
    }

    /// Energy in kilocalories.
    public var calories: Double
    /// Protein in grams.
    public var protein: Double
    /// Carbohydrates in grams.
    public var carbohydrates: Double
    /// Fat in grams.
    public var fat: Double

    /// Creates a nutrition value. Negative inputs are clamped to zero.
    public init(calories: Double = 0, protein: Double = 0, carbohydrates: Double = 0, fat: Double = 0) {
        self.calories = max(calories, 0)
        self.protein = max(protein, 0)
        self.carbohydrates = max(carbohydrates, 0)
        self.fat = max(fat, 0)
    }

    /// No energy and no macronutrients.
    public static let zero = Nutrition()

    /// Reads or writes one value. Negative writes are clamped to zero.
    public subscript(field: Field) -> Double {
        get {
            switch field {
            case .calories: calories
            case .protein: protein
            case .carbohydrates: carbohydrates
            case .fat: fat
            }
        }
        set {
            let value = max(newValue, 0)
            switch field {
            case .calories: calories = value
            case .protein: protein = value
            case .carbohydrates: carbohydrates = value
            case .fat: fat = value
            }
        }
    }

    /// Every value multiplied by `factor`. Negative factors give ``zero``.
    public func scaled(by factor: Double) -> Nutrition {
        let factor = factor.isFinite ? max(factor, 0) : 0
        return Nutrition(
            calories: calories * factor,
            protein: protein * factor,
            carbohydrates: carbohydrates * factor,
            fat: fat * factor
        )
    }

    /// Adds two nutrition values component by component.
    public static func + (lhs: Nutrition, rhs: Nutrition) -> Nutrition {
        Nutrition(
            calories: lhs.calories + rhs.calories,
            protein: lhs.protein + rhs.protein,
            carbohydrates: lhs.carbohydrates + rhs.carbohydrates,
            fat: lhs.fat + rhs.fat
        )
    }

    /// Adds `rhs` to `lhs` in place.
    public static func += (lhs: inout Nutrition, rhs: Nutrition) {
        lhs = lhs + rhs
    }

    /// Converts kilojoules to kilocalories (1 kcal = 4.184 kJ).
    public static func kilocalories(fromKilojoules kilojoules: Double) -> Double {
        kilojoules / 4.184
    }
}

extension Sequence where Element == Nutrition {
    /// The component-wise sum of all nutrition values, or ``Nutrition/zero`` when empty.
    public func sum() -> Nutrition {
        reduce(.zero, +)
    }
}

/// How many of a meal's items have nutrition values.
///
/// The UI uses this to avoid showing "0 kcal" for a meal nobody entered values for.
public enum NutritionCompleteness: Sendable, Hashable {
    /// Every item has values (and there is at least one item).
    case complete
    /// Some items have values and some don't.
    case partial
    /// No item has values, or there are no items.
    case none

    /// The completeness of a list of items.
    public init(items: [MealItem]) {
        let withValues = items.count(where: \.hasNutrition)
        if withValues == 0 {
            self = .none
        } else {
            self = withValues == items.count ? .complete : .partial
        }
    }

    /// The completeness of several meals or days taken together.
    public static func combining(_ parts: some Sequence<NutritionCompleteness>) -> NutritionCompleteness {
        var sawComplete = false
        var sawNone = false
        for part in parts {
            switch part {
            case .partial: return .partial
            case .complete: sawComplete = true
            case .none: sawNone = true
            }
        }
        switch (sawComplete, sawNone) {
        case (true, true): return .partial
        case (true, false): return .complete
        default: return .none
        }
    }
}
