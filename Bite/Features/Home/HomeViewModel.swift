import BiteDomain
import Foundation
import OSLog
import Observation

/// Home's state (PRD HOM-1): today's meals and totals, recent meals to log again, and an
/// unsaved meal to recover. Kept fresh by the store; restart ``observe()`` when the day changes.
@Observable
final class HomeViewModel {
    /// Today's meals, oldest first, with their totals.
    private(set) var today: MealDay
    /// Distinct recent meals for the "Again?" row, newest first.
    private(set) var recentMeals: [Meal] = []
    private(set) var hasLoaded = false
    /// A meal the user didn't finish confirming, stored less than 24 hours ago.
    private(set) var recoverableDraft: StoredDraft?

    @ObservationIgnored private let mealStore: any MealStoring
    @ObservationIgnored private let draftStore: any DraftStoring
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: () -> Date

    init(
        mealStore: any MealStoring,
        draftStore: any DraftStoring,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = { .now }
    ) {
        self.mealStore = mealStore
        self.draftStore = draftStore
        self.calendar = calendar
        self.now = now
        today = MealDay(interval: MealDay.interval(containing: now(), calendar: calendar), meals: [])
    }

    /// Follows today's and recent meals until the calling task is cancelled. Call from `.task`.
    ///
    /// One stream covers both: from ``RecentMeals/lookback`` before today to midnight tonight.
    func observe() async {
        let todayInterval = MealDay.interval(containing: now(), calendar: calendar)
        let interval = DateInterval(
            start: todayInterval.start.addingTimeInterval(-RecentMeals.lookback), end: todayInterval.end)
        for await meals in mealStore.mealUpdates(in: interval) {
            today = MealDay(interval: todayInterval, meals: meals.filter { todayInterval.contains($0.loggedAt) })
            recentMeals = RecentMeals.make(from: meals)
            hasLoaded = true
        }
    }

    // MARK: Recovery

    /// Looks for an unsaved meal to offer. Drafts older than 24 hours are removed.
    func checkForRecovery() async {
        do {
            guard let stored = try await draftStore.loadDraft() else {
                recoverableDraft = nil
                return
            }
            if stored.isRecoverable(now: now()) {
                recoverableDraft = stored
            } else {
                recoverableDraft = nil
                try await draftStore.clearDraft()
            }
        } catch {
            Log.ui.error("Reading the recovery draft failed: \(error)")
            recoverableDraft = nil
        }
    }

    /// Hides the banner and returns the draft to confirm. The stored copy stays until the
    /// meal is saved or discarded, in case the app is ended again.
    func continueRecovery() -> MealDraft? {
        defer { recoverableDraft = nil }
        return recoverableDraft?.draft
    }

    /// Deletes the unsaved meal.
    func discardRecovery() async {
        recoverableDraft = nil
        do {
            try await draftStore.clearDraft()
        } catch {
            Log.ui.error("Discarding the recovery draft failed: \(error)")
        }
    }

    // MARK: Repeat

    /// A fresh copy of `meal`, logged now, for the editor to confirm (PRD CAP-7).
    func repeatDraft(of meal: Meal) -> MealDraft {
        MealDraft.repeating(meal, multiplier: 1, now: now())
    }
}
