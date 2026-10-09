import BiteDomain
import Foundation
import OSLog
import Observation

/// The Recent and Saved lists, kept fresh by the stores (PRD CAP-7).
@Observable
final class RepeatMealsModel {
    /// The 10 most recent distinct meals from the last 60 days.
    private(set) var recentMeals: [Meal] = []
    private(set) var hasLoadedRecent = false
    /// Favourites, by name.
    private(set) var savedMeals: [SavedMeal] = []
    private(set) var hasLoadedSaved = false
    /// Set when renaming or deleting a favourite failed.
    var actionFailed = false

    @ObservationIgnored private let mealStore: any MealStoring
    @ObservationIgnored private let savedMealStore: any SavedMealStoring
    @ObservationIgnored private let now: () -> Date

    init(mealStore: any MealStoring, savedMealStore: any SavedMealStoring, now: @escaping () -> Date = { .now }) {
        self.mealStore = mealStore
        self.savedMealStore = savedMealStore
        self.now = now
    }

    /// Follows recent meals until the calling task is cancelled. Call from `.task`.
    func observeRecent() async {
        let end = now()
        let interval = DateInterval(start: end.addingTimeInterval(-RecentMeals.lookback), end: end)
        for await meals in mealStore.mealUpdates(in: interval) {
            recentMeals = RecentMeals.make(from: meals)
            hasLoadedRecent = true
        }
    }

    /// Follows favourites until the calling task is cancelled. Call from `.task`.
    func observeSaved() async {
        for await meals in savedMealStore.savedMealUpdates() {
            savedMeals = meals.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            hasLoadedSaved = true
        }
    }

    /// Renames a favourite. Blank names are ignored.
    func rename(_ savedMeal: SavedMeal, to name: String) async {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != savedMeal.name else { return }
        var renamed = savedMeal
        renamed.name = name
        renamed.updatedAt = now()
        do {
            _ = try await savedMealStore.save(renamed)
        } catch {
            Log.capture.error("Renaming a favourite failed: \(error)")
            actionFailed = true
        }
    }

    /// Deletes a favourite. Meals logged from it are kept.
    func delete(_ savedMeal: SavedMeal) async {
        do {
            try await savedMealStore.delete(savedMealID: savedMeal.id)
        } catch {
            Log.capture.error("Deleting a favourite failed: \(error)")
            actionFailed = true
        }
    }
}
