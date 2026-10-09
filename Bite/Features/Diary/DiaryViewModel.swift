import BiteDomain
import Foundation
import Observation

/// Diary state: meals of the recent past grouped by calendar day, kept fresh by the store.
@Observable
final class DiaryViewModel {
    /// How many days back the Diary shows. Phase 1 adds paging.
    static let windowInDays = 30

    private(set) var days: [MealDay] = []
    private(set) var hasLoaded = false

    var isEmpty: Bool {
        hasLoaded && days.isEmpty
    }

    @ObservationIgnored private let store: any MealStoring
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: () -> Date

    init(store: any MealStoring, calendar: Calendar = .autoupdatingCurrent, now: @escaping () -> Date = { .now }) {
        self.store = store
        self.calendar = calendar
        self.now = now
    }

    /// The span shown: from local midnight `windowInDays - 1` days ago to the end of today.
    var interval: DateInterval {
        let today = MealDay.interval(containing: now(), calendar: calendar)
        let firstDay = calendar.date(byAdding: .day, value: -(Self.windowInDays - 1), to: today.start) ?? today.start
        return DateInterval(start: MealDay.interval(containing: firstDay, calendar: calendar).start, end: today.end)
    }

    /// Follows store updates until the calling task is cancelled. Call from `.task`.
    func observe() async {
        for await meals in store.mealUpdates(in: interval) {
            days = MealDay.group(meals, calendar: calendar)
            hasLoaded = true
        }
    }
}
