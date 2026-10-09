import BiteDesignSystem
import BiteDomain
import SwiftUI

/// A compact card in Home's "Again?" row: one tap logs the meal again, for confirming.
///
/// Dedicated rather than a ``MealRow``: it is narrow, scrolls sideways and is a button.
struct RepeatMealCard: View {
    let meal: Meal
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 148

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: BiteSpacing.xSmall) {
                HStack(alignment: .top) {
                    MealThumbnail(photo: meal.primaryPhoto, category: meal.category)
                    Spacer(minLength: BiteSpacing.xxSmall)
                    Image(systemName: "arrow.counterclockwise.circle.fill")
                        .font(.biteTitle)
                        .foregroundStyle(.biteBrandOrangeStrong)
                        .accessibilityHidden(true)
                }
                Text(mealName: meal)
                    .font(.biteHeadline)
                    .foregroundStyle(.biteTextPrimary)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                CaloriesText(meal: meal)
                    .font(.biteCaption)
            }
            .frame(width: min(width, 320), alignment: .leading)
            .biteCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(.repeatMealHint))
    }
}

#Preview("Light", traits: .seededDependencies) {
    RepeatCardPreview()
}

#Preview("Dark", traits: .seededDependencies) {
    RepeatCardPreview()
        .preferredColorScheme(.dark)
}

#Preview("AX5", traits: .seededDependencies) {
    RepeatCardPreview()
        .dynamicTypeSize(.accessibility5)
}

private struct RepeatCardPreview: View {
    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: BiteSpacing.small) {
                ForEach(Meal.previewSamples(now: .now)) { meal in
                    RepeatMealCard(meal: meal) {}
                }
            }
            .padding(BiteSpacing.medium)
        }
        .background(.biteBackground)
    }
}
