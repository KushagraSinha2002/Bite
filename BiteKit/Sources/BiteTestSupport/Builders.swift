import BiteDomain
import Foundation

/// Fixed calendars and dates so tests don't depend on the machine's time zone.
public enum TestCalendar {
    /// A Gregorian calendar in `identifier`'s time zone (default Asia/Kolkata).
    public static func gregorian(timeZone identifier: String = "Asia/Kolkata") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier) ?? .gmt
        return calendar
    }

    /// A date in `calendar`, falling back to the reference date if the components are invalid.
    public static func date(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0,
        in calendar: Calendar = gregorian()
    ) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
            ?? Date(timeIntervalSinceReferenceDate: 0)
    }
}

extension Nutrition {
    /// Whether every value is within `tolerance` of `other`'s, for comparing computed values.
    public func isApproximatelyEqual(to other: Nutrition?, tolerance: Double = 0.001) -> Bool {
        guard let other else { return false }
        return Nutrition.Field.allCases.allSatisfy { abs(self[$0] - other[$0]) <= tolerance }
    }
}

extension MealItem {
    /// An item with values, defaulting to a plausible bowl of dal.
    public static func sample(
        name: String = "Dal",
        calories: Double = 150,
        protein: Double = 9,
        carbohydrates: Double = 20,
        fat: Double = 4,
        provenance: Provenance = .user,
        position: Int = 0
    ) -> MealItem {
        let nutrition = Nutrition(calories: calories, protein: protein, carbohydrates: carbohydrates, fat: fat)
        return MealItem(
            position: position,
            name: name,
            portion: Portion(amount: 1, unit: .serving, label: "one katori"),
            nutrition: nutrition,
            estimatedNutrition: provenance == .user ? nil : nutrition,
            provenance: provenance
        )
    }
}

extension Meal {
    /// A named meal with one item, logged at `loggedAt`.
    public static func sample(
        name: String? = "Dal chawal",
        loggedAt: Date = TestCalendar.date(2026, 10, 9, 13),
        items: [MealItem] = [.sample()],
        source: MealSource = .text
    ) -> Meal {
        Meal(loggedAt: loggedAt, name: name, source: source, items: items, createdAt: loggedAt, updatedAt: loggedAt)
    }
}

extension ProductRecord {
    /// A biscuit pack with per-100 g and per-serving values.
    public static func sample(barcode: Barcode) -> ProductRecord {
        ProductRecord(
            barcode: barcode,
            name: "Glucose Biscuits",
            brand: "Parle-G",
            facts: NutritionFacts(
                per100: Nutrition(calories: 454, protein: 6.9, carbohydrates: 77, fat: 13),
                perServing: Nutrition(calories: 85, protein: 1.3, carbohydrates: 14.4, fat: 2.4),
                servingAmount: 18.8,
                servingLabel: "4 biscuits (18.8 g)"
            )
        )
    }
}
