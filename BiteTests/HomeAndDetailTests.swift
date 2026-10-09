import BiteDomain
import BiteTestSupport
import Foundation
import Testing

@testable import Bite

struct HomeViewModelTests {
    private let calendar = TestCalendar.gregorian()
    private var now: Date { TestCalendar.date(2026, 10, 9, 15, in: calendar) }

    private func model(meals: FakeMealStore, drafts: FakeDraftStore = FakeDraftStore()) -> HomeViewModel {
        HomeViewModel(mealStore: meals, draftStore: drafts, calendar: calendar, now: { [now] in now })
    }

    @Test func splitsTodayFromRecentMeals() async throws {
        let store = FakeMealStore(meals: [
            .sample(name: "Poha", loggedAt: TestCalendar.date(2026, 10, 9, 8, in: calendar)),
            .sample(name: "Thali", loggedAt: TestCalendar.date(2026, 10, 9, 13, in: calendar)),
            .sample(name: "Khichdi", loggedAt: TestCalendar.date(2026, 10, 8, 20, in: calendar)),
            .sample(name: "Biryani", loggedAt: TestCalendar.date(2026, 7, 1, 20, in: calendar)),
        ])
        let model = model(meals: store)
        let observation = Task { await model.observe() }
        defer { observation.cancel() }

        try await waitUntil { model.hasLoaded }
        #expect(model.today.meals.map(\.name) == ["Poha", "Thali"])
        #expect(model.today.totalNutrition.calories == 300)
        #expect(model.recentMeals.map(\.name) == ["Thali", "Poha", "Khichdi"])
    }

    @Test func todayUpdatesWhenAMealIsSaved() async throws {
        let store = FakeMealStore()
        let model = model(meals: store)
        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        try await waitUntil { model.hasLoaded }
        #expect(model.today.meals.isEmpty)

        try await store.save(.sample(name: "Dosa", loggedAt: now.addingTimeInterval(-600)))
        try await waitUntil { model.today.meals.count == 1 }
        #expect(model.recentMeals.map(\.name) == ["Dosa"])
    }

    @Test func offersADraftYoungerThanADay() async {
        let draft = MealDraft(meal: .sample(name: "Upma"))
        let drafts = FakeDraftStore(stored: StoredDraft(draft: draft, savedAt: now.addingTimeInterval(-3600)))
        let model = model(meals: FakeMealStore(), drafts: drafts)

        await model.checkForRecovery()
        #expect(model.recoverableDraft?.draft == draft)

        #expect(model.continueRecovery() == draft)
        #expect(model.recoverableDraft == nil)
        #expect(await drafts.stored != nil)
    }

    @Test func removesADraftOlderThanADay() async {
        let stored = StoredDraft(draft: MealDraft(meal: .sample()), savedAt: now.addingTimeInterval(-25 * 3600))
        let drafts = FakeDraftStore(stored: stored)
        let model = model(meals: FakeMealStore(), drafts: drafts)

        await model.checkForRecovery()
        #expect(model.recoverableDraft == nil)
        #expect(await drafts.stored == nil)
    }

    @Test func discardingTheDraftClearsIt() async {
        let stored = StoredDraft(draft: MealDraft(meal: .sample()), savedAt: now.addingTimeInterval(-60))
        let drafts = FakeDraftStore(stored: stored)
        let model = model(meals: FakeMealStore(), drafts: drafts)
        await model.checkForRecovery()

        await model.discardRecovery()
        #expect(model.recoverableDraft == nil)
        #expect(await drafts.stored == nil)
    }

    @Test func repeatingAMealMakesAFreshCopyLoggedNow() {
        let meal = Meal.sample(name: "Rajma chawal", loggedAt: TestCalendar.date(2026, 10, 8, 13, in: calendar))
        let draft = model(meals: FakeMealStore()).repeatDraft(of: meal)

        #expect(draft.meal.id != meal.id)
        #expect(draft.meal.name == "Rajma chawal")
        #expect(draft.meal.loggedAt == now)
        #expect(draft.meal.source == .repeatMeal)
    }
}

struct MealDetailModelTests {
    private let meal = Meal.sample(name: "Paneer tikka")

    @Test func followsEditsAndNoticesDeletion() async throws {
        let store = FakeMealStore(meals: [meal])
        let model = MealDetailModel(mealID: meal.id, mealStore: store, savedMealStore: FakeSavedMealStore())
        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        try await waitUntil { model.state != .loading }
        #expect(model.state == .loaded(meal))

        var edited = meal
        edited.name = "Paneer tikka masala"
        try await store.save(edited)
        try await waitUntil {
            if case .loaded(let current) = model.state { return current.name == "Paneer tikka masala" }
            return false
        }

        await store.delete(mealID: meal.id)
        try await waitUntil { model.state == .deleted }
    }

    @Test func togglesTheFavourite() async throws {
        let saved = FakeSavedMealStore()
        let model = MealDetailModel(mealID: meal.id, mealStore: FakeMealStore(meals: [meal]), savedMealStore: saved)
        let observation = Task { await model.observe() }
        let favourites = Task { await model.observeFavourite() }
        defer {
            observation.cancel()
            favourites.cancel()
        }
        try await waitUntil { model.state != .loading }

        await model.toggleFavourite()
        try await waitUntil { model.isFavourite }
        #expect(await saved.savedMeals().map(\.sourceMealID) == [meal.id])

        await model.toggleFavourite()
        try await waitUntil { !model.isFavourite }
        #expect(await saved.savedMeals().isEmpty)
    }
}

struct DayClockTests {
    private final class Now {
        var date: Date
        init(_ date: Date) { self.date = date }
    }

    @Test func changesOnlyWhenTheDayChanges() {
        let calendar = TestCalendar.gregorian()
        let now = Now(TestCalendar.date(2026, 10, 9, 23, 58, in: calendar))
        let clock = DayClock(calendar: { calendar }, now: { now.date })
        let today = clock.today

        now.date = TestCalendar.date(2026, 10, 9, 23, 59, in: calendar)
        clock.refresh()
        #expect(clock.today == today)

        now.date = TestCalendar.date(2026, 10, 10, 0, 1, in: calendar)
        clock.refresh()
        #expect(clock.today == TestCalendar.date(2026, 10, 10, 0, 0, in: calendar))
    }

    @Test func followsATimeZoneChange() {
        var calendar = TestCalendar.gregorian(timeZone: "Asia/Kolkata")
        let instant = TestCalendar.date(2026, 10, 9, 2, in: calendar)
        let clock = DayClock(calendar: { calendar }, now: { instant })

        calendar = TestCalendar.gregorian(timeZone: "America/New_York")
        clock.refresh()
        #expect(clock.today == TestCalendar.date(2026, 10, 8, 0, 0, in: calendar))
    }
}

struct TimeOfDayTests {
    @Test(arguments: [
        (4, TimeOfDay.night), (5, .morning), (11, .morning), (12, .afternoon), (16, .afternoon),
        (17, .evening), (21, .evening), (22, .night),
    ])
    func greetsByTheHour(hour: Int, expected: TimeOfDay) {
        let calendar = TestCalendar.gregorian()
        #expect(TimeOfDay(date: TestCalendar.date(2026, 10, 9, hour, in: calendar), calendar: calendar) == expected)
    }
}
