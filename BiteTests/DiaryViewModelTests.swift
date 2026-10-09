import BiteDomain
import BiteTestSupport
import Foundation
import Testing

@testable import Bite

struct DiaryViewModelTests {
    private let calendar = TestCalendar.gregorian()
    private var now: Date { TestCalendar.date(2026, 10, 9, 15, in: calendar) }

    @Test func emitsDaysGroupedNewestFirst() async throws {
        let store = FakeMealStore()
        let model = DiaryViewModel(store: store, calendar: calendar, now: { [now] in now })
        let observation = Task { await model.observe() }
        defer { observation.cancel() }

        try await store.save(Meal.sample(name: "Khichdi", loggedAt: now.addingTimeInterval(-24 * 3600)))
        try await store.save(Meal.sample(name: "Thali", loggedAt: now.addingTimeInterval(-2 * 3600)))
        try await waitUntil { model.days.count == 2 }

        #expect(model.days.map { $0.meals.map(\.name) } == [["Thali"], ["Khichdi"]])
        #expect(!model.isEmpty)
    }

    @Test func emptyStoreShowsEmptyStateOnlyAfterLoading() async throws {
        let model = DiaryViewModel(store: FakeMealStore(), calendar: calendar, now: { [now] in now })
        #expect(!model.isEmpty)

        let observation = Task { await model.observe() }
        defer { observation.cancel() }

        try await waitUntil { model.hasLoaded }
        #expect(model.isEmpty)
    }

    @Test func observesThirtyDaysEndingAtMidnightTonight() async throws {
        let store = FakeMealStore()
        let model = DiaryViewModel(store: store, calendar: calendar, now: { [now] in now })

        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        try await waitUntil { await !store.requestedIntervals.isEmpty }

        let interval = try #require(await store.requestedIntervals.first)
        let today = MealDay.interval(containing: now, calendar: calendar)
        #expect(interval.end == today.end)
        #expect(calendar.dateComponents([.day], from: interval.start, to: interval.end).day == 30)
    }

    @Test func loadsAnotherThirtyDaysWhileOlderMealsExist() async throws {
        let old = Meal.sample(name: "Pongal", loggedAt: TestCalendar.date(2026, 8, 20, 9, in: calendar))
        let store = FakeMealStore(meals: [old, .sample(name: "Thali", loggedAt: now)])
        let model = DiaryViewModel(store: store, calendar: calendar, now: { [now] in now })

        var observation = Task { await model.observe() }
        try await waitUntil { model.hasLoaded }
        #expect(model.days.flatMap(\.meals).map(\.name) == ["Thali"])
        #expect(model.hasMore)

        model.loadMore()
        observation.cancel()
        observation = Task { await model.observe() }
        defer { observation.cancel() }
        try await waitUntil { model.days.count == 2 }

        #expect(model.pageCount == 2)
        #expect(model.days.flatMap(\.meals).map(\.name) == ["Thali", "Pongal"])
        #expect(!model.hasMore)
        model.loadMore()
        #expect(model.pageCount == 2)
    }

    @Test func hasNothingMoreWhenEveryMealIsShown() async throws {
        let store = FakeMealStore(meals: [.sample(loggedAt: now)])
        let model = DiaryViewModel(store: store, calendar: calendar, now: { [now] in now })
        let observation = Task { await model.observe() }
        defer { observation.cancel() }

        try await waitUntil { model.hasLoaded }
        #expect(!model.hasMore)
    }
}
