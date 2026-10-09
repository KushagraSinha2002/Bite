import Foundation

/// The meals logged on one calendar day (PRD HOM-3: totals reset at local midnight).
public struct MealDay: Identifiable, Hashable, Sendable {
    /// The day's span, from local midnight to the next local midnight.
    public let interval: DateInterval
    /// The day's meals, oldest first.
    public let meals: [Meal]

    /// The start of the day; unique per day.
    public var id: Date {
        interval.start
    }

    /// The sum of every meal's nutrition.
    public var totalNutrition: Nutrition {
        meals.map(\.totalNutrition).sum()
    }

    /// Whether ``totalNutrition`` covers every meal's items.
    public var nutritionCompleteness: NutritionCompleteness {
        .combining(meals.map(\.nutritionCompleteness))
    }

    /// Creates a day. Meals are sorted oldest first.
    public init(interval: DateInterval, meals: [Meal]) {
        self.interval = interval
        self.meals = meals.sorted { $0.loggedAt < $1.loggedAt }
    }

    /// The calendar day containing `date`, from local midnight to the next local midnight.
    ///
    /// Handles days that are 23 or 25 hours long around daylight saving changes.
    public static func interval(containing date: Date, calendar: Calendar) -> DateInterval {
        if let interval = calendar.dateInterval(of: .day, for: date) {
            return interval
        }
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return DateInterval(start: start, end: end)
    }

    /// Groups meals by calendar day, newest day first. Days without meals are omitted.
    public static func group(_ meals: [Meal], calendar: Calendar) -> [MealDay] {
        let byDay = Dictionary(grouping: meals) { interval(containing: $0.loggedAt, calendar: calendar) }
        return
            byDay
            .map { MealDay(interval: $0.key, meals: $0.value) }
            .sorted { $0.interval.start > $1.interval.start }
    }
}
