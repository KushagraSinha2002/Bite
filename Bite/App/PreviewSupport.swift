import BiteDomain
import SwiftUI

/// Preview environment backed by an in-memory store seeded with today's sample meals.
struct SeededDependencies: PreviewModifier {
    static func makeSharedContext() async throws -> AppDependencies {
        try await AppDependencies.preview(seeded: true)
    }

    func body(content: Content, context: AppDependencies) -> some View {
        content
            .dependencies(context)
            .environment(AppRouter())
            .environment(DayClock())
    }
}

/// Preview environment backed by an empty in-memory store.
struct EmptyDependencies: PreviewModifier {
    static func makeSharedContext() async throws -> AppDependencies {
        try await AppDependencies.preview(seeded: false)
    }

    func body(content: Content, context: AppDependencies) -> some View {
        content
            .dependencies(context)
            .environment(AppRouter())
            .environment(DayClock())
    }
}

extension PreviewTrait where T == Preview.ViewTraits {
    /// In-memory dependencies with sample meals.
    static var seededDependencies: Self { .modifier(SeededDependencies()) }
    /// In-memory dependencies with no meals.
    static var emptyDependencies: Self { .modifier(EmptyDependencies()) }
}

extension Meal {
    /// A plausible day of Indian meals for previews.
    static func previewSamples(now: Date, calendar: Calendar = .current) -> [Meal] {
        let today = calendar.startOfDay(for: now)
        func at(_ hour: Int, dayOffset: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: today) ?? today
            return calendar.date(byAdding: .hour, value: hour, to: day) ?? day
        }
        return [
            Meal(
                loggedAt: at(8),
                name: "Poha and chai",
                tags: ["Breakfast"],
                source: .camera,
                items: [
                    MealItem(
                        position: 0, name: "Poha",
                        nutrition: Nutrition(calories: 250, protein: 5, carbohydrates: 45, fat: 6)),
                    MealItem(
                        position: 1, name: "Masala chai",
                        nutrition: Nutrition(calories: 90, protein: 3, carbohydrates: 12, fat: 3)),
                ],
                overallConfidence: Confidence(0.86)
            ),
            Meal(
                loggedAt: at(13),
                name: "Dal chawal",
                tags: ["Lunch"],
                source: .camera,
                items: [
                    MealItem(
                        position: 0, name: "Rice",
                        nutrition: Nutrition(calories: 230, protein: 4, carbohydrates: 50, fat: 1)),
                    MealItem(
                        position: 1, name: "Dal",
                        nutrition: Nutrition(calories: 150, protein: 9, carbohydrates: 20, fat: 4)),
                ],
                overallConfidence: Confidence(0.72)
            ),
            Meal(
                loggedAt: at(17),
                category: .food,
                source: .camera,
                items: [MealItem(position: 0, name: "Snack", nutrition: Nutrition(calories: 180))],
                overallConfidence: Confidence(0.3)
            ),
            Meal(
                loggedAt: at(20, dayOffset: -1),
                name: "Paneer tikka",
                tags: ["Dinner"],
                source: .text,
                items: [
                    MealItem(
                        position: 0, name: "Paneer tikka",
                        nutrition: Nutrition(calories: 420, protein: 24, carbohydrates: 12, fat: 30))
                ]
            ),
        ]
    }
}
