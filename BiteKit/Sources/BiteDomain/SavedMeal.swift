import Foundation

/// A favourite: a named template of items the user can log again in one tap (PRD CAP-7).
///
/// A saved meal is independent of the meal it was made from. Deleting that meal keeps the
/// favourite, and photos are never part of it.
public struct SavedMeal: Identifiable, Hashable, Sendable, Codable {
    /// Stable identity.
    public let id: UUID
    /// The favourite's name, shown in the Saved list.
    public var name: String
    /// Food or a kind of drink.
    public var category: MealCategory
    /// Tags copied into each logged meal.
    public var tags: [String]
    /// The items in display order.
    public var items: [MealItem]
    /// The meal this favourite was made from, if it still matters for showing a filled star.
    public var sourceMealID: Meal.ID?
    /// When the favourite was created.
    public let createdAt: Date
    /// When the favourite was last changed.
    public var updatedAt: Date

    /// Creates a saved meal.
    public init(
        id: UUID = UUID(),
        name: String,
        category: MealCategory = .food,
        tags: [String] = [],
        items: [MealItem] = [],
        sourceMealID: Meal.ID? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.tags = tags
        self.items = items
        self.sourceMealID = sourceMealID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// A favourite made from `meal`. Unknown meals are named `fallbackName`.
    public init(from meal: Meal, fallbackName: String, now: Date = .now) {
        self.init(
            name: meal.name ?? fallbackName,
            category: meal.category,
            tags: meal.tags,
            items: meal.items,
            sourceMealID: meal.id,
            createdAt: now,
            updatedAt: now
        )
    }

    /// The sum of the nutrition of items that have values.
    public var totalNutrition: Nutrition {
        items.compactMap(\.nutrition).sum()
    }

    /// How many items have values.
    public var nutritionCompleteness: NutritionCompleteness {
        NutritionCompleteness(items: items)
    }
}

/// Builds the Recent list: distinct meals, newest first.
public enum RecentMeals {
    /// How far back Recent looks.
    public static let lookback: TimeInterval = 60 * 24 * 3600

    /// The `limit` most recent distinct meals in `meals`.
    ///
    /// Meals count as the same when their names and item names match, ignoring case,
    /// spacing and item order. Unknown meals without items are skipped: there is nothing
    /// to repeat.
    public static func make(from meals: [Meal], limit: Int = 10) -> [Meal] {
        var seen = Set<String>()
        var result: [Meal] = []
        for meal in meals.sorted(by: { $0.loggedAt > $1.loggedAt }) {
            guard result.count < limit else { break }
            if meal.isUnknown && meal.items.isEmpty {
                continue
            }
            if seen.insert(key(for: meal)).inserted {
                result.append(meal)
            }
        }
        return result
    }

    static func key(for meal: Meal) -> String {
        let name = normalize(meal.name ?? "")
        let items = meal.items.map { normalize($0.name) }.sorted().joined(separator: "|")
        return "\(name)#\(items)"
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
