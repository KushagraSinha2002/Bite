import Foundation

/// Rules that decide whether a meal can be saved.
public enum MealValidation {
    /// A reason a meal can't be saved yet.
    public enum Issue: Hashable, Sendable {
        /// The meal has no name, items, photo or note.
        case empty
        /// An item has no name.
        case itemNameMissing(MealItem.ID)
        /// A value is above its limit.
        case valueTooLarge(MealItem.ID, Nutrition.Field)
        /// The meal time is in the future.
        case timeInFuture
    }

    /// The most calories one item may have.
    public static let maximumCalories = 10_000.0
    /// The most grams of one macronutrient one item may have.
    public static let maximumMacroGrams = 1_000.0
    /// The longest meal or item name, in characters.
    public static let maximumNameLength = 100
    /// The longest note, in characters.
    public static let maximumNotesLength = 500
    /// Clock drift allowed between picking a time and saving.
    public static let futureTolerance: TimeInterval = 60

    /// Everything that stops `meal` from being saved; empty when it can be saved.
    ///
    /// - Parameter hasNewPhotos: Whether the draft carries photos not yet in ``Meal/photos``.
    public static func issues(for meal: Meal, hasNewPhotos: Bool = false, now: Date) -> [Issue] {
        var issues: [Issue] = []
        let hasName = normalizedName(meal.name) != nil
        let hasNote = !meal.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if !hasName && meal.items.isEmpty && meal.photos.isEmpty && !hasNewPhotos && !hasNote {
            issues.append(.empty)
        }
        for item in meal.items {
            if normalizedName(item.name) == nil {
                issues.append(.itemNameMissing(item.id))
            }
            guard let nutrition = item.nutrition else { continue }
            for field in Nutrition.Field.allCases where nutrition[field] > limit(for: field) {
                issues.append(.valueTooLarge(item.id, field))
            }
        }
        if meal.loggedAt.timeIntervalSince(now) > futureTolerance {
            issues.append(.timeInFuture)
        }
        return issues
    }

    /// The upper limit for `field`.
    public static func limit(for field: Nutrition.Field) -> Double {
        field == .calories ? maximumCalories : maximumMacroGrams
    }

    /// `name` with surrounding whitespace removed and inner runs collapsed, capped at
    /// ``maximumNameLength``; `nil` when nothing is left.
    public static func normalizedName(_ name: String?) -> String? {
        guard let name else { return nil }
        let collapsed = name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !collapsed.isEmpty else { return nil }
        return String(collapsed.prefix(maximumNameLength))
    }

    /// `meal` ready to save: names normalised, notes trimmed and capped, duplicate tags removed,
    /// and item positions renumbered from 0. An empty dish name becomes the item names, as
    /// "Chikki" or "Rice and dal"; with no named items either, the meal is Unknown.
    public static func normalized(_ meal: Meal) -> Meal {
        var meal = meal
        meal.notes = String(meal.notes.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maximumNotesLength))
        var seenTags = Set<String>()
        meal.tags = meal.tags.compactMap(normalizedName).filter { seenTags.insert($0.lowercased()).inserted }
        meal.items = meal.items.enumerated().map { index, item in
            var item = item
            item.position = index
            item.name = normalizedName(item.name) ?? item.name
            return item
        }
        let itemNames = meal.items.compactMap { normalizedName($0.name) }
        meal.name =
            normalizedName(meal.name)
            ?? (itemNames.isEmpty ? nil : normalizedName(itemNames.formatted(.list(type: .and))))
        return meal
    }
}
