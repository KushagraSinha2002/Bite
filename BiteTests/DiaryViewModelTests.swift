import BiteDomain
import Foundation
import Testing

@testable import Bite

struct DiaryViewModelTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata") ?? .gmt
        return calendar
    }()

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: 9, hour: 15)) ?? .now
    }

    @Test func emitsDaysGroupedNewestFirst() async throws {
        let store = FakeMealStore()
        let model = DiaryViewModel(store: store, calendar: calendar, now: { [now] in now })
        let lunch = Meal(loggedAt: now.addingTimeInterval(-2 * 3600), name: "Thali")
        let yesterday = Meal(loggedAt: now.addingTimeInterval(-24 * 3600), name: "Khichdi")

        let observation = Task { await model.observe() }
        defer { observation.cancel() }

        await store.send([yesterday, lunch])
        try await waitUntil { model.days.count == 2 }

        #expect(model.days.map { $0.meals.map(\.name) } == [["Thali"], ["Khichdi"]])
        #expect(!model.isEmpty)
    }

    @Test func emptyStoreShowsEmptyStateOnlyAfterLoading() async throws {
        let store = FakeMealStore()
        let model = DiaryViewModel(store: store, calendar: calendar, now: { [now] in now })
        #expect(!model.isEmpty)

        let observation = Task { await model.observe() }
        defer { observation.cancel() }

        await store.send([])
        try await waitUntil { model.hasLoaded }
        #expect(model.isEmpty)
    }

    @Test func observesThirtyDaysEndingAtMidnightTonight() async throws {
        let store = FakeMealStore()
        let model = DiaryViewModel(store: store, calendar: calendar, now: { [now] in now })

        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        try await waitUntil { await store.requestedInterval != nil }

        let interval = try #require(await store.requestedInterval)
        let today = MealDay.interval(containing: now, calendar: calendar)
        #expect(interval.end == today.end)
        #expect(calendar.dateComponents([.day], from: interval.start, to: interval.end).day == 30)
    }

    private func waitUntil(
        timeout: Duration = .seconds(2),
        _ condition: () async -> Bool
    ) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)
        while await !condition() {
            guard clock.now < deadline else {
                Issue.record("Timed out waiting for condition")
                return
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}

/// A `MealStoring` whose updates are driven by the test.
private actor FakeMealStore: MealStoring {
    private(set) var requestedInterval: DateInterval?
    private var continuation: AsyncStream<[Meal]>.Continuation?
    private var pending: [[Meal]] = []

    func save(_ meal: Meal) async throws -> Meal { meal }
    func delete(mealID: Meal.ID) async throws {}
    func meals(in interval: DateInterval) async throws -> [Meal] { [] }

    nonisolated func mealUpdates(in interval: DateInterval) -> AsyncStream<[Meal]> {
        let (stream, continuation) = AsyncStream.makeStream(of: [Meal].self)
        Task { await self.attach(continuation, interval: interval) }
        return stream
    }

    func send(_ meals: [Meal]) {
        if let continuation {
            continuation.yield(meals)
        } else {
            pending.append(meals)
        }
    }

    private func attach(_ continuation: AsyncStream<[Meal]>.Continuation, interval: DateInterval) {
        requestedInterval = interval
        self.continuation = continuation
        for meals in pending {
            continuation.yield(meals)
        }
        pending.removeAll()
    }
}
