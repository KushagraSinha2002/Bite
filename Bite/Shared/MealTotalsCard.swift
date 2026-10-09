import BiteDesignSystem
import BiteDomain
import SwiftUI

/// A meal's totals, honest about items without values. Used by the editor and meal detail.
struct MealTotalsCard: View {
    let meal: Meal

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.xSmall) {
            Text(.editorTotalTitle)
                .font(.biteHeadline)
                .foregroundStyle(.biteTextPrimary)
                .accessibilityAddTraits(.isHeader)
            CaloriesText(meal: meal)
                .font(.biteTitle)
            if meal.nutritionCompleteness != .none {
                let total = meal.totalNutrition
                MacroBreakdown(protein: total.protein, carbohydrates: total.carbohydrates, fat: total.fat)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .biteCard()
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light", traits: .seededDependencies) {
    MealTotalsCard(meal: Meal.previewSamples(now: .now)[0])
        .padding(BiteSpacing.medium)
        .background(.biteBackground)
}

#Preview("Dark", traits: .seededDependencies) {
    MealTotalsCard(meal: Meal.previewSamples(now: .now)[1])
        .padding(BiteSpacing.medium)
        .background(.biteBackground)
        .preferredColorScheme(.dark)
}
