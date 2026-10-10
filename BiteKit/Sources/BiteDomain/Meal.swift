import Foundation

/// A logged meal or drink.
///
/// This is a value type. Features edit a copy and hand it to a ``MealStoring``
/// implementation, which persists it and bumps ``revision``.
public struct Meal: Identifiable, Hashable, Sendable, Codable {
    /// Stable identity, preserved across edits and used as HealthKit sync identifier.
    public let id: UUID
    /// When the meal was eaten.
    public var loggedAt: Date
    /// The meal's name, or `nil` for an Unknown meal (PRD CON-4).
    public var name: String?
    /// Food or a kind of drink.
    public var category: MealCategory
    /// Free-form tags, for example "Breakfast".
    public var tags: [String]
    /// Optional notes.
    public var notes: String
    /// How the meal entered Bite.
    public var source: MealSource
    /// The items in display order.
    public var items: [MealItem]
    /// Attached photos.
    public var photos: [MealPhoto]
    /// How sure Bite is about the meal as a whole.
    public var overallConfidence: Confidence?
    /// Whether this meal is written to Apple Health. Off unless the user opted in (PRD HK-1).
    public var healthSyncEnabled: Bool
    /// Increments on every saved edit; becomes `HKMetadataKeySyncVersion`.
    public var revision: Int
    /// When the meal was first saved.
    public let createdAt: Date
    /// When the meal was last saved.
    public var updatedAt: Date

    /// Creates a meal.
    public init(
        id: UUID = UUID(),
        loggedAt: Date = .now,
        name: String? = nil,
        category: MealCategory = .food,
        tags: [String] = [],
        notes: String = "",
        source: MealSource = .text,
        items: [MealItem] = [],
        photos: [MealPhoto] = [],
        overallConfidence: Confidence? = nil,
        healthSyncEnabled: Bool = false,
        revision: Int = 0,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.loggedAt = loggedAt
        self.name = name
        self.category = category
        self.tags = tags
        self.notes = notes
        self.source = source
        self.items = items
        self.photos = photos
        self.overallConfidence = overallConfidence
        self.healthSyncEnabled = healthSyncEnabled
        self.revision = revision
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Whether Bite could not identify the meal (PRD CON-4).
    public var isUnknown: Bool {
        name == nil
    }

    /// The sum of the nutrition of items that have values; items without values are skipped.
    public var totalNutrition: Nutrition {
        items.compactMap(\.nutrition).sum()
    }

    /// Whether ``totalNutrition`` covers every item, some of them, or none.
    public var nutritionCompleteness: NutritionCompleteness {
        NutritionCompleteness(items: items)
    }

    /// The photo that represents the meal: the primary photo, or the first one.
    public var primaryPhoto: MealPhoto? {
        photos.first { $0.role == .primary } ?? photos.first
    }

    /// The calorie-weighted mean of each item's lower confidence, so a big uncertain item
    /// counts for more than a small one. Items without identity confidence don't count;
    /// `nil` when none has it.
    public static func overallConfidence(of items: [MealItem]) -> Confidence? {
        let weighted = items.compactMap { item -> (weight: Double, value: Double)? in
            guard let identity = item.identityConfidence?.value else { return nil }
            let value = min(identity, item.portionConfidence?.value ?? identity)
            return (max(item.nutrition?.calories ?? 0, 1), value)
        }
        let total = weighted.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return nil }
        return Confidence(weighted.reduce(0) { $0 + $1.weight * $1.value } / total)
    }
}
