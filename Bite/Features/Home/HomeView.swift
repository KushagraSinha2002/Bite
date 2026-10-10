import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Home (PRD HOM-1): Bite at the top centre with a time-of-day line, quick capture, meals
/// to log again, today's totals and today's meals.
struct HomeView: View {
    @Environment(\.mealStore) private var mealStore
    @Environment(\.draftStore) private var draftStore
    @Environment(AppRouter.self) private var router
    @State private var model: HomeViewModel?
    #if DEBUG
        @State private var isBenchmarkPresented = false
    #endif

    var body: some View {
        Group {
            if let model {
                HomeFeed(model: model)
            } else {
                Color.clear
            }
        }
        .background(.biteBackground)
        .navigationTitle(Text(.appName))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    router.present(.settings)
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel(Text(.homeSettings))
                .accessibilityIdentifier("home-settings")
            }
            #if DEBUG
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isBenchmarkPresented = true
                    } label: {
                        Image(systemName: "scalemass")
                    }
                    .accessibilityLabel(Text(verbatim: "Benchmark"))
                    .accessibilityIdentifier("home-benchmark")
                }
            #endif
        }
        #if DEBUG
            .fullScreenCover(isPresented: $isBenchmarkPresented) {
                BenchmarkView()
            }
        #endif
        .onAppear {
            guard model == nil else { return }
            model = HomeViewModel(mealStore: mealStore, draftStore: draftStore)
        }
    }
}

private struct HomeFeed: View {
    let model: HomeViewModel

    @Environment(AppRouter.self) private var router
    @Environment(DayClock.self) private var dayClock
    @State private var pendingDeletion: Meal?
    @State private var celebration: UUID?

    var body: some View {
        List {
            Section {
                HomeGreeting(isCelebrating: celebration != nil, hopTrigger: router.loggedMeals)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            if let stored = model.recoverableDraft {
                Section {
                    RecoveryBanner(stored: stored) {
                        if let draft = model.continueRecovery() {
                            router.present(.confirm(draft))
                        }
                    } onDiscard: {
                        Task { await model.discardRecovery() }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                QuickCaptureButtons()
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            if !model.recentMeals.isEmpty {
                Section {
                    AgainRow(meals: model.recentMeals) { meal in
                        router.present(.confirm(model.repeatDraft(of: meal)))
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                } header: {
                    SectionTitle(text: Text(.homeAgainTitle))
                }
            }

            Section {
                TodaySummaryCard(day: model.today)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            } header: {
                SectionTitle(text: Text(.homeTodayTitle))
            }

            if !model.today.meals.isEmpty {
                Section {
                    ForEach(Array(model.today.meals.reversed().enumerated()), id: \.element.id) { index, meal in
                        NavigationLink(value: Route.meal(meal.id)) {
                            MealRow(meal: meal)
                        }
                        .mealRowActions(for: meal) { pendingDeletion = meal }
                        .accessibilityIdentifier("today-meal-\(index)")
                    }
                    .listRowBackground(Rectangle().fill(.biteSurface))
                } header: {
                    SectionTitle(text: Text(.homeTodayMealsTitle))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .listSectionSpacing(.compact)
        .contentMargins(.top, 0, for: .scrollContent)
        .contentMargins(.bottom, BiteSpacing.xxLarge, for: .scrollContent)
        .accessibilityIdentifier("home-feed")
        .confirmMealDeletion($pendingDeletion)
        .task(id: dayClock.today) { await model.observe() }
        .task(id: router.sheet == nil) {
            guard router.sheet == nil else { return }
            await model.checkForRecovery()
        }
        .onChange(of: router.loggedMeals) {
            celebration = UUID()
            AccessibilityNotification.Announcement(String(localized: .homeJoy)).post()
        }
        .task(id: celebration) {
            guard celebration != nil else { return }
            try? await Task.sleep(for: .seconds(3))
            celebration = nil
        }
    }
}

// MARK: Sections

/// A section title in Bite's type, in place of the system's small caps.
private struct SectionTitle: View {
    let text: Text

    var body: some View {
        text
            .font(.biteTitle)
            .foregroundStyle(.biteTextPrimary)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Bite and a line for the time of day, or a cheer just after a meal is logged.
private struct HomeGreeting: View {
    let isCelebrating: Bool
    let hopTrigger: Int

    var body: some View {
        VStack(spacing: BiteSpacing.small) {
            MascotView(expression: isCelebrating ? .celebrating : .happy, size: 132, hopTrigger: hopTrigger)
            TimelineView(.everyMinute) { context in
                SpeechBubble {
                    if isCelebrating {
                        Text(.homeJoy)
                    } else {
                        Text(TimeOfDay(date: context.date).greeting)
                    }
                }
                .frame(maxWidth: 320)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.snappy, value: isCelebrating)
    }
}

/// Parts of the day, for Home's greeting.
enum TimeOfDay: Equatable {
    case morning
    case afternoon
    case evening
    case night

    init(date: Date, calendar: Calendar = .autoupdatingCurrent) {
        switch calendar.component(.hour, from: date) {
        case 5..<12: self = .morning
        case 12..<17: self = .afternoon
        case 17..<22: self = .evening
        default: self = .night
        }
    }

    var greeting: LocalizedStringResource {
        switch self {
        case .morning: .homeGreetingMorning
        case .afternoon: .homeGreetingAfternoon
        case .evening: .homeGreetingEvening
        case .night: .homeGreetingNight
        }
    }
}

/// "Continue your unsaved meal?" for a draft the app was ended before saving.
private struct RecoveryBanner: View {
    let stored: StoredDraft
    let onContinue: () -> Void
    let onDiscard: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            HStack(alignment: .top, spacing: BiteSpacing.small) {
                MealThumbnail(
                    photo: stored.draft.meal.primaryPhoto, category: stored.draft.meal.category,
                    draftPhoto: stored.draft.newPhotos.first)
                VStack(alignment: .leading, spacing: BiteSpacing.xxSmall) {
                    Text(.homeRecoveryTitle)
                        .font(.biteHeadline)
                        .foregroundStyle(.biteTextPrimary)
                    Text(mealName: stored.draft.meal)
                        .font(.biteCallout)
                        .foregroundStyle(.biteTextSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            ViewThatFits {
                HStack(spacing: BiteSpacing.small) { buttons }
                VStack(spacing: BiteSpacing.small) { buttons }
            }
        }
        .biteCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recovery-banner")
    }

    @ViewBuilder private var buttons: some View {
        Button(action: onContinue) {
            Text(.commonContinue)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.glassProminent)
        .tint(BiteColor.prominentFill)
        .accessibilityIdentifier("recovery-continue")
        Button(role: .destructive, action: onDiscard) {
            Text(.editorDiscard)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.glass)
        .accessibilityIdentifier("recovery-discard")
    }
}

/// Photo, Describe and Barcode: the capture sheet, opened in that mode.
private struct QuickCaptureButtons: View {
    private static let modes: [CaptureMode] = [.photo, .describe, .barcode]

    @Environment(AppRouter.self) private var router
    @Environment(\.captureTransition) private var captureTransition
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: BiteSpacing.small))
            : AnyLayout(HStackLayout(spacing: BiteSpacing.small))
        layout {
            ForEach(Self.modes) { mode in
                button(for: mode)
            }
        }
    }

    @ViewBuilder private func button(for mode: CaptureMode) -> some View {
        let button = Button {
            router.present(.capture(mode))
        } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    Label {
                        Text(mode.title)
                    } icon: {
                        Image(systemName: mode.symbolName)
                    }
                    .labelStyle(.titleAndIcon)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(spacing: BiteSpacing.xxSmall) {
                        Image(systemName: mode.symbolName)
                            .font(.biteTitle)
                        Text(mode.title)
                            .font(.biteCallout)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(minHeight: 56)
        }
        .accessibilityIdentifier("home-capture-\(mode.rawValue)")
        .captureTransitionSource(for: mode, in: captureTransition)

        if mode == .photo {
            button
                .buttonStyle(.glassProminent)
                .tint(BiteColor.prominentFill)
        } else {
            button
                .buttonStyle(.glass)
        }
    }
}

/// Recent meals, one tap from being logged again.
private struct AgainRow: View {
    let meals: [Meal]
    let onRepeat: (Meal) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: BiteSpacing.small) {
                ForEach(Array(meals.enumerated()), id: \.element.id) { index, meal in
                    RepeatMealCard(meal: meal) { onRepeat(meal) }
                        .accessibilityIdentifier("repeat-card-\(index)")
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }
}

/// Today's calories and macros, or a gentle empty state.
private struct TodaySummaryCard: View {
    let day: MealDay

    var body: some View {
        Group {
            if day.meals.isEmpty {
                VStack(spacing: BiteSpacing.xxSmall) {
                    Text(.homeTodayEmptyTitle)
                        .font(.biteHeadline)
                        .foregroundStyle(.biteTextPrimary)
                    Text(.homeTodayEmptyMessage)
                        .font(.biteCallout)
                        .foregroundStyle(.biteTextSecondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, BiteSpacing.xSmall)
            } else {
                VStack(alignment: .leading, spacing: BiteSpacing.xSmall) {
                    CaloriesText(day: day)
                        .font(.biteNumeral)
                    if day.nutritionCompleteness != .none {
                        let total = day.totalNutrition
                        MacroBreakdown(protein: total.protein, carbohydrates: total.carbohydrates, fat: total.fat)
                    }
                    Text(.homeMealCount(day.meals.count))
                        .font(.biteCaption)
                        .foregroundStyle(.biteTextSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .biteCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("today-summary")
    }
}

#Preview("Light", traits: .seededDependencies) {
    NavigationStack {
        HomeView()
    }
}

#Preview("Dark", traits: .seededDependencies) {
    NavigationStack {
        HomeView()
    }
    .preferredColorScheme(.dark)
}

#Preview("Empty, AX5", traits: .emptyDependencies) {
    NavigationStack {
        HomeView()
    }
    .dynamicTypeSize(.accessibility5)
}
