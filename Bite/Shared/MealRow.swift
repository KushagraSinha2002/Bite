import BiteDesignSystem
import BiteDomain
import SwiftUI

/// One meal in a list: thumbnail, name, time and calories. Used by Home's today list,
/// Diary, and the Recent and Saved capture lists.
///
/// At accessibility text sizes the parts stack vertically so names never break mid-word.
struct MealRow: View {
    let meal: Meal
    /// Shows how long ago the meal was ("Yesterday") instead of the time, for lists that
    /// span several days.
    var showsDay = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: BiteSpacing.xSmall) {
                    MealThumbnail(photo: meal.primaryPhoto, category: meal.category)
                    details
                    calories
                }
            } else {
                HStack(spacing: BiteSpacing.small) {
                    MealThumbnail(photo: meal.primaryPhoto, category: meal.category)
                    details
                    Spacer(minLength: BiteSpacing.xSmall)
                    calories
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.xxSmall) {
            Text(mealName: meal)
                .font(.biteHeadline)
                .foregroundStyle(.biteTextPrimary)
            Group {
                if showsDay {
                    Text(meal.loggedAt, format: .relative(presentation: .named))
                } else {
                    Text(meal.loggedAt, format: .dateTime.hour().minute())
                }
            }
            .font(.biteCaption)
            .foregroundStyle(.biteTextSecondary)
        }
    }

    private var calories: some View {
        CaloriesText(meal: meal)
            .font(.biteCallout)
    }
}

extension Text {
    /// The meal's name, or "Unknown meal" when Bite couldn't identify it (PRD CON-4).
    init(mealName meal: Meal) {
        if let name = meal.name {
            self.init(verbatim: name)
        } else {
            self.init(.mealUnknownName)
        }
    }
}

#Preview("Light", traits: .seededDependencies) {
    MealRowPreview()
}

#Preview("Dark", traits: .seededDependencies) {
    MealRowPreview()
        .preferredColorScheme(.dark)
}

#Preview("AX5", traits: .seededDependencies) {
    MealRowPreview()
        .dynamicTypeSize(.accessibility5)
}

private struct MealRowPreview: View {
    private let meals: [Meal] = {
        var samples = Meal.previewSamples(now: .now)
        samples.append(
            Meal(
                name: "Masala oats",
                source: .text,
                items: [
                    MealItem(
                        position: 0, name: "Oats",
                        nutrition: Nutrition(calories: 150, protein: 5, carbohydrates: 27, fat: 3)),
                    MealItem(position: 1, name: "Peanuts"),
                ]
            ))
        samples.append(Meal(name: "Chai", category: .tea, source: .text, items: [MealItem(name: "Chai")]))
        return samples
    }()

    var body: some View {
        List(meals) { meal in
            MealRow(meal: meal)
        }
    }
}
