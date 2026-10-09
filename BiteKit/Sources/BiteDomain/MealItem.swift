import Foundation

/// One food or drink within a meal, for example "rice" or "dal".
public struct MealItem: Identifiable, Hashable, Sendable, Codable {
    /// Stable identity, preserved across edits.
    public let id: UUID
    /// Display order within the meal, starting at 0.
    public var position: Int
    /// What the item is, for example "Basmati rice".
    public var name: String
    /// How much was eaten.
    public var portion: Portion
    /// The nutrition currently counted for this item, including user edits.
    ///
    /// `nil` means "no values yet": the item is named but nobody entered numbers. Such
    /// items are left out of totals instead of counting as zero.
    public var nutrition: Nutrition?
    /// The values as their source first gave them (estimate, label or database).
    ///
    /// Kept next to user edits as correction history (PRD CON-3) and used to derive
    /// per-value provenance (CON-7).
    public var estimatedNutrition: Nutrition?
    /// How sure Bite is about what the item is.
    public var identityConfidence: Confidence?
    /// How sure Bite is about how much was eaten.
    public var portionConfidence: Confidence?
    /// Where the item's values came from originally.
    public var provenance: Provenance
    /// The packaged product's barcode, when the item came from a barcode or label scan.
    public var barcode: Barcode?

    /// Creates a meal item.
    public init(
        id: UUID = UUID(),
        position: Int = 0,
        name: String,
        portion: Portion = Portion(),
        nutrition: Nutrition? = nil,
        estimatedNutrition: Nutrition? = nil,
        identityConfidence: Confidence? = nil,
        portionConfidence: Confidence? = nil,
        provenance: Provenance = .user,
        barcode: Barcode? = nil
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
        self.barcode = barcode
    }

    /// Whether the item has nutrition values.
    public var hasNutrition: Bool {
        nutrition != nil
    }

    /// Whether the user changed the nutrition after its source gave it.
    public var isCorrected: Bool {
        guard let estimatedNutrition else { return false }
        return estimatedNutrition != nutrition
    }

    /// Where one value came from (PRD CON-7), or `nil` when the item has no values.
    ///
    /// A value equal to the source's original value keeps the item's ``provenance``;
    /// a value the user changed is ``Provenance/user``.
    public func provenance(of field: Nutrition.Field) -> Provenance? {
        guard let nutrition else { return nil }
        guard provenance != .user else { return .user }
        guard let estimatedNutrition else { return provenance }
        return Self.isSameValue(nutrition[field], estimatedNutrition[field]) ? provenance : .user
    }

    /// The item with its portion and every value multiplied by `factor`.
    ///
    /// The source values scale too, so scaling alone never turns a value into "You".
    public func scaled(by factor: Double) -> MealItem {
        var item = self
        item.portion = portion.scaled(by: factor)
        item.nutrition = nutrition?.scaled(by: factor)
        item.estimatedNutrition = estimatedNutrition?.scaled(by: factor)
        return item
    }

    /// Values are edited as decimals, so compare with a tolerance below display precision.
    private static func isSameValue(_ lhs: Double, _ rhs: Double) -> Bool {
        abs(lhs - rhs) < 0.005
    }
}
