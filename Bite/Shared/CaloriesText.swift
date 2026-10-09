import BiteDesignSystem
import BiteDomain
import SwiftUI

/// The only view that prints calories.
///
/// It respects "Hide calories" (PRD MIN-1) and never shows "0 kcal" for food nobody
/// entered values for: no values reads "No values yet", and a partial total reads
/// "At least 450 kcal". Style it with `.font(_:)` like any text.
struct CaloriesText: View {
    /// What the text says.
    enum Content: Equatable {
        /// Calories are hidden; nothing is shown.
        case hidden
        /// No item has values.
        case noValues
        /// Every item has values.
        case total(Double)
        /// Some items have values; the total is a lower bound.
        case atLeast(Double)

        init(calories: Double, completeness: NutritionCompleteness, hideCalories: Bool) {
            switch (hideCalories, completeness) {
            case (true, _): self = .hidden
            case (false, .none): self = .noValues
            case (false, .partial): self = .atLeast(calories)
            case (false, .complete): self = .total(calories)
            }
        }

        /// The visible text, or `nil` when hidden.
        func text(locale: Locale) -> String? {
            switch self {
            case .hidden: nil
            case .noValues: String(localized: .caloriesNoValues)
            case .total(let calories): NutritionFormat.calories(calories, locale: locale)
            case .atLeast(let calories):
                String(localized: .caloriesAtLeast(NutritionFormat.calories(calories, locale: locale)))
            }
        }

        /// The text VoiceOver reads, with units spelled out.
        func spokenText(locale: Locale) -> String? {
            switch self {
            case .hidden: nil
            case .noValues: String(localized: .caloriesNoValues)
            case .total(let calories): NutritionFormat.caloriesSpoken(calories, locale: locale)
            case .atLeast(let calories):
                String(localized: .caloriesAtLeast(NutritionFormat.caloriesSpoken(calories, locale: locale)))
            }
        }
    }

    private let calories: Double
    private let completeness: NutritionCompleteness

    @Environment(AppPreferences.self) private var preferences
    @Environment(\.locale) private var locale

    /// Calories with how complete they are.
    init(calories: Double, completeness: NutritionCompleteness) {
        self.calories = calories
        self.completeness = completeness
    }

    /// A meal's calories.
    init(meal: Meal) {
        self.init(calories: meal.totalNutrition.calories, completeness: meal.nutritionCompleteness)
    }

    /// A day's calories.
    init(day: MealDay) {
        self.init(calories: day.totalNutrition.calories, completeness: day.nutritionCompleteness)
    }

    var body: some View {
        let content = Content(calories: calories, completeness: completeness, hideCalories: preferences.hideCalories)
        if let text = content.text(locale: locale) {
            Text(verbatim: text)
                .monospacedDigit()
                .foregroundStyle(content == .noValues ? BiteColor.textSecondary : BiteColor.macroCalories)
                .accessibilityLabel(Text(verbatim: content.spokenText(locale: locale) ?? text))
        }
    }
}

#Preview("Light", traits: .seededDependencies) {
    CaloriesTextPreview()
}

#Preview("Dark", traits: .seededDependencies) {
    CaloriesTextPreview()
        .preferredColorScheme(.dark)
}

#Preview("AX5", traits: .seededDependencies) {
    CaloriesTextPreview()
        .dynamicTypeSize(.accessibility5)
}

private struct CaloriesTextPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            CaloriesText(calories: 452, completeness: .complete)
            CaloriesText(calories: 250, completeness: .partial)
            CaloriesText(calories: 0, completeness: .none)
        }
        .font(.biteHeadline)
        .biteCard()
        .padding(BiteSpacing.medium)
        .background(.biteBackground)
    }
}
