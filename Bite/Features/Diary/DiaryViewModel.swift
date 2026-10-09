import BiteDomain
import Foundation
import Observation

/// Diary state: meals grouped by calendar day, newest first, kept fresh by the store.
///
/// It starts with the last 30 days and grows by 30 days at a time as you scroll, stopping
/// at the first meal ever logged. Restart ``observe()`` when ``pageCount`` or the day changes.
@Observable
final class DiaryViewModel {
    /// How many days each page adds.
    static let pageInDays = 30

    private(set) var days: [MealDay] = []
    private(set) var hasLoaded = false
    /// How many pages are shown.
    private(set) var pageCount = 1
    /// When the oldest meal was logged, or `nil` when there are none.
    private(set) var earliestLoggedAt: Date?

    var isEmpty: Bool {
        hasLoaded && days.isEmpty
    }

    /// Whether older meals exist before ``interval``.
    var hasMore: Bool {
        guard let earliestLoggedAt else { return false }
        return earliestLoggedAt < interval.start
    }

    @ObservationIgnored private let store: any MealStoring
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: () -> Date

    init(store: any MealStoring, calendar: Calendar = .autoupdatingCurrent, now: @escaping () -> Date = { .now }) {
        self.store = store
        self.calendar = calendar
        self.now = now
    }

    /// The span shown: from local midnight `pageCount × 30 - 1` days ago to the end of today.
    var interval: DateInterval {
        let today = MealDay.interval(containing: now(), calendar: calendar)
        let dayCount = pageCount * Self.pageInDays
        let firstDay = calendar.date(byAdding: .day, value: -(dayCount - 1), to: today.start) ?? today.start
        return DateInterval(start: MealDay.interval(containing: firstDay, calendar: calendar).start, end: today.end)
    }

    /// Follows store updates until the calling task is cancelled. Call from `.task`.
    func observe() async {
        for await meals in store.mealUpdates(in: interval) {
            earliestLoggedAt = try? await store.earliestLoggedAt()
            days = MealDay.group(meals, calendar: calendar)
            hasLoaded = true
        }
    }

    /// Adds the next 30 days, if older meals exist.
    func loadMore() {
        guard hasMore else { return }
        pageCount += 1
    }
}
