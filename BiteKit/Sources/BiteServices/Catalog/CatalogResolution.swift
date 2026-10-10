import BiteDomain
import Foundation

extension Food {
    /// The serving whose label matches `label`, such as "1 katori", ignoring case and punctuation.
    func serving(labelled label: String) -> Serving? {
        let label = FoodCatalog.normalized(label)
        guard !label.isEmpty else { return nil }
        return servings.first { FoodCatalog.normalized($0.label) == label }
    }

    /// How much of the food `portion` is, in ``per100Unit``: grams and millilitres convert
    /// through ``density``, servings count the matching serving or else the typical one.
    func amount(of portion: Portion) -> Double {
        switch portion.unit {
        case .gram:
            return amount(grams: portion.amount ?? typicalServing.amount)
        case .milliliter:
            let milliliters = portion.amount ?? typicalServing.amount
            return per100Unit == .milliliter ? milliliters : milliliters * density
        case .serving:
            return (portion.amount ?? 1) * (serving(labelled: portion.baseLabel) ?? typicalServing).amount
        }
    }
}

extension FoodCatalog {
    /// How sure a described item's name and portion are: the user said them, so exact names
    /// and stated weights are trusted more than anything a photo gives.
    enum DescribedConfidence {
        static let exactName = 0.9
        static let partialName = 0.6
        static let statedWeight = 0.9
        static let statedCount = 0.7
        static let noPortion = 0.35
    }

    /// `item` with this catalog's values for its portion, and the facts the editor rescales
    /// with, or `nil` when the catalog doesn't know the food.
    ///
    /// An exact match takes the catalog's name; a partial one keeps the user's words. Portions
    /// become the food's own unit: a stated weight or volume, or servings the catalog lists.
    public func resolve(_ item: MealItem) -> (item: MealItem, facts: NutritionFacts)? {
        guard let match = match(item.name) else { return nil }
        let food = match.food
        let stated = item.portion
        let serving = food.serving(labelled: stated.baseLabel) ?? food.typicalServing
        var resolved = item
        let portionConfidence: Double
        if stated.unit != .serving, stated.amount != nil {
            resolved.portion = Portion(amount: food.amount(of: stated), unit: food.per100Unit)
            portionConfidence = DescribedConfidence.statedWeight
        } else {
            resolved.portion = .servings(stated.amount ?? 1, each: serving.label)
            portionConfidence = stated.amount == nil ? DescribedConfidence.noPortion : DescribedConfidence.statedCount
        }
        if match.kind == .exact {
            resolved.name = food.name
        }
        let nutrition = food.nutrition(amount: food.amount(of: resolved.portion))
        resolved.nutrition = nutrition
        resolved.estimatedNutrition = nutrition
        resolved.provenance = .estimate
        resolved.identityConfidence = Confidence(
            match.kind == .exact ? DescribedConfidence.exactName : DescribedConfidence.partialName)
        resolved.portionConfidence = Confidence(portionConfidence)
        let facts = NutritionFacts(
            per100Unit: food.per100Unit, per100: food.per100, servingAmount: serving.amount,
            servingLabel: serving.label)
        return (resolved, facts)
    }
}
