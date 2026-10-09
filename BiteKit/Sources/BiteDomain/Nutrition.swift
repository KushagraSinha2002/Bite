import Foundation

/// Energy and macronutrients for a food item or a whole meal.
///
/// Bite tracks calories and the three macronutrients only (MVP scope).
/// Values are never negative; initializers clamp negative input to zero.
public struct Nutrition: Hashable, Sendable, Codable {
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
}

extension Sequence where Element == Nutrition {
    /// The component-wise sum of all nutrition values, or ``Nutrition/zero`` when empty.
    public func sum() -> Nutrition {
        reduce(.zero, +)
    }
}
