import Foundation

/// One food or drink within a meal, for example "rice" or "dal".
public struct MealItem: Identifiable, Hashable, Sendable {
    /// Stable identity, preserved across edits.
    public let id: UUID
    /// Display order within the meal, starting at 0.
    public var position: Int
    /// What the item is, for example "Basmati rice".
    public var name: String
    /// How much was eaten.
    public var portion: Portion
    /// The nutrition currently counted for this item, including user edits.
    public var nutrition: Nutrition
    /// The original estimate, kept next to user edits as correction history (PRD CON-3).
    public var estimatedNutrition: Nutrition?
    /// How sure Bite is about what the item is.
    public var identityConfidence: Confidence?
    /// How sure Bite is about how much was eaten.
    public var portionConfidence: Confidence?
    /// Where ``nutrition`` came from.
    public var provenance: Provenance

    /// Creates a meal item.
    public init(
        id: UUID = UUID(),
        position: Int = 0,
        name: String,
        portion: Portion = Portion(),
        nutrition: Nutrition = .zero,
        estimatedNutrition: Nutrition? = nil,
        identityConfidence: Confidence? = nil,
        portionConfidence: Confidence? = nil,
        provenance: Provenance = .user
    ) {
        self.id = id
        self.position = position
        self.name = name
        self.portion = portion
        self.nutrition = nutrition
        self.estimatedNutrition = estimatedNutrition
        self.identityConfidence = identityConfidence
        self.portionConfidence = portionConfidence
        self.provenance = provenance
    }

    /// Whether the user changed the nutrition after Bite estimated it.
    public var isCorrected: Bool {
        guard let estimatedNutrition else { return false }
        return estimatedNutrition != nutrition
    }
}
