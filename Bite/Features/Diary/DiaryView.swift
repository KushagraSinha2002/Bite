import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Diary: every meal of the last 30 days, grouped by day, newest first.
struct DiaryView: View {
    @Environment(\.mealStore) private var mealStore
    @State private var model: DiaryViewModel?

    var body: some View {
        Group {
            if let model, model.hasLoaded {
                if model.isEmpty {
                    DiaryEmptyState()
                } else {
                    DiaryList(days: model.days)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(.biteBackground)
        .navigationTitle(Text(.tabDiary))
        .task {
            let model = DiaryViewModel(store: mealStore)
            self.model = model
            await model.observe()
        }
    }
}

private struct DiaryEmptyState: View {
    var body: some View {
        ContentUnavailableView {
            Label {
                Text(.diaryEmptyTitle)
            } icon: {
                Image(.mascotSleepy)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120, height: 120)
                    .accessibilityHidden(true)
            }
        } description: {
            Text(.diaryEmptyMessage)
        }
        .accessibilityIdentifier("diary-empty-state")
    }
}

private struct DiaryList: View {
    let days: [MealDay]

    var body: some View {
        List {
            ForEach(days) { day in
                Section {
                    ForEach(day.meals) { meal in
                        MealRow(meal: meal)
                    }
                } header: {
                    Text(day.interval.start, format: .dateTime.weekday(.wide).day().month(.wide))
                }
            }
            .listRowBackground(Rectangle().fill(.biteSurface))
        }
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier("diary-list")
    }
}

private struct MealRow: View {
    let meal: Meal

    @Environment(AppPreferences.self) private var preferences

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: BiteSpacing.small) {
            VStack(alignment: .leading, spacing: BiteSpacing.xxSmall) {
                Group {
                    if let name = meal.name {
                        Text(verbatim: name)
                    } else {
                        Text(.mealUnknownName)
                    }
                }
                .font(.biteHeadline)
                .foregroundStyle(.biteTextPrimary)

                Text(meal.loggedAt, format: .dateTime.hour().minute())
                    .font(.biteCaption)
                    .foregroundStyle(.biteTextSecondary)
            }
            Spacer()
            if !preferences.hideCalories {
                Text(
                    Measurement(value: meal.totalNutrition.calories, unit: UnitEnergy.kilocalories),
                    format: .measurement(
                        width: .abbreviated, usage: .asProvided,
                        numberFormatStyle: .number.precision(.fractionLength(0)))
                )
                .font(.biteCallout.monospacedDigit())
                .foregroundStyle(.biteMacroCalories)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light", traits: .seededDependencies) {
    NavigationStack {
        DiaryView()
    }
}

#Preview("Dark", traits: .seededDependencies) {
    NavigationStack {
        DiaryView()
    }
    .preferredColorScheme(.dark)
}

#Preview("Empty", traits: .emptyDependencies) {
    NavigationStack {
        DiaryView()
    }
}
