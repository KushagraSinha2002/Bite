import BiteDomain
import Foundation

/// Chooses calories when a source states energy in kcal, kJ or both.
enum Energy {
    /// The calories to trust.
    ///
    /// When both are given and one is wrong (a common data-entry and OCR slip), the value
    /// that agrees with the macros by ``NutritionCheck`` wins, kcal first. When neither or
    /// both agree, or macros are missing, kcal wins over converted kJ.
    static func calories(
        kcal: Double?,
        kilojoules: Double?,
        protein: Double?,
        carbohydrates: Double?,
        fat: Double?
    ) -> Double? {
        let candidates = [kcal, kilojoules.map(Nutrition.kilocalories(fromKilojoules:))].compactMap(\.self)
        guard let first = candidates.first else { return nil }
        guard let protein, let carbohydrates, let fat else { return first }
        return candidates.first { candidate in
            NutritionCheck.check(
                Nutrition(calories: candidate, protein: protein, carbohydrates: carbohydrates, fat: fat)
            ) == .plausible
        } ?? first
    }
}
