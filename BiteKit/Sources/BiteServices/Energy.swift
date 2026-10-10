import BiteDomain
import Foundation

/// Chooses calories when a source states energy in kcal, kJ or both.
enum Energy {
    /// The calories to trust.
    ///
    /// When both are given and one is wrong (a common data-entry and OCR slip), the value
    /// that agrees with the macros by ``NutritionCheck`` wins, kcal first. When neither or
    /// both agree, or macros are missing, kcal wins over converted kJ.
    ///
    /// `expected` is what another column of the same source implies, such as per 100 g scaled
    /// to the serving. When given, the first candidate within 5% of it wins, else the closest,
    /// so both columns use the same energy figure: small servings are too small for the macro
    /// check to tell kcal from kJ.
    static func calories(
        kcal: Double?,
        kilojoules: Double?,
        protein: Double?,
        carbohydrates: Double?,
        fat: Double?,
        expected: Double? = nil
    ) -> Double? {
        let candidates = [kcal, kilojoules.map(Nutrition.kilocalories(fromKilojoules:))].compactMap(\.self)
        guard let first = candidates.first else { return nil }
        if let expected, candidates.count > 1 {
            return candidates.first { abs($0 - expected) <= abs(expected) * 0.05 }
                ?? candidates.min { abs($0 - expected) < abs($1 - expected) }
        }
        guard let protein, let carbohydrates, let fat else { return first }
        return candidates.first { candidate in
            NutritionCheck.check(
                Nutrition(calories: candidate, protein: protein, carbohydrates: carbohydrates, fat: fat)
            ) == .plausible
        } ?? first
    }
}
