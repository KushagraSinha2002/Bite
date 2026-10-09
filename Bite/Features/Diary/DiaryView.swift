import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Diary: every meal, grouped by day, newest first, loading older days as you scroll.
struct DiaryView: View {
    @Environment(\.mealStore) private var mealStore
    @State private var model: DiaryViewModel?

    var body: some View {
        Group {
            if let model {
                DiaryContent(model: model)
            } else {
                Color.clear
            }
        }
        .background(.biteBackground)
        .navigationTitle(Text(.tabDiary))
        .onAppear {
            guard model == nil else { return }
            model = DiaryViewModel(store: mealStore)
        }
    }
}

private struct DiaryContent: View {
    /// What the store stream depends on; it restarts when either changes.
    private struct StreamKey: Hashable {
        let today: Date
        let pageCount: Int
    }

    let model: DiaryViewModel

    @Environment(DayClock.self) private var dayClock
    @State private var pendingDeletion: Meal?

    var body: some View {
        Group {
            if !model.hasLoaded {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.isEmpty {
                DiaryEmptyState()
            } else {
                DiaryList(days: model.days, hasMore: model.hasMore, onLoadMore: model.loadMore) { meal in
                    pendingDeletion = meal
                }
            }
        }
        .confirmMealDeletion($pendingDeletion)
        .task(id: StreamKey(today: dayClock.today, pageCount: model.pageCount)) {
            await model.observe()
        }
    }
}

private struct DiaryEmptyState: View {
    var body: some View {
        ScrollView {
            MascotMessage(expression: .sleepy, title: Text(.diaryEmptyTitle), message: Text(.diaryEmptyMessage))
                .padding(.top, BiteSpacing.xxLarge)
        }
        .accessibilityIdentifier("diary-empty-state")
    }
}

private struct DiaryList: View {
    let days: [MealDay]
    let hasMore: Bool
    let onLoadMore: () -> Void
    let onDelete: (Meal) -> Void

    var body: some View {
        List {
            ForEach(days) { day in
                Section {
                    ForEach(day.meals.reversed()) { meal in
                        NavigationLink(value: Route.meal(meal.id)) {
                            MealRow(meal: meal)
                        }
                        .mealRowActions(for: meal) { onDelete(meal) }
                    }
                } header: {
                    DayHeader(day: day)
                }
            }
            .listRowBackground(Rectangle().fill(.biteSurface))

            if hasMore {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .onAppear(perform: onLoadMore)
                    .accessibilityIdentifier("diary-loading-more")
            }
        }
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier("diary-list")
    }
}

/// A day's date and calories. Dedicated rather than Home's summary card: one dense line.
private struct DayHeader: View {
    let day: MealDay

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: BiteSpacing.xxSmall))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: BiteSpacing.small))
        layout {
            Text(day.interval.start, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.biteHeadline)
                .foregroundStyle(.biteTextPrimary)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: BiteSpacing.xSmall)
            }
            CaloriesText(day: day)
                .font(.biteCallout)
        }
        .textCase(nil)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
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

#Preview("AX5", traits: .seededDependencies) {
    NavigationStack {
        DiaryView()
    }
    .dynamicTypeSize(.accessibility5)
}

#Preview("Empty", traits: .emptyDependencies) {
    NavigationStack {
        DiaryView()
    }
}
