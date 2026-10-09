import BiteDomain
import Foundation
import OSLog
import Observation

/// Meal detail's state: one meal and whether it's a favourite, kept fresh by the stores,
/// so edits show at once and a deletion elsewhere is noticed.
@Observable
final class MealDetailModel {
    enum State: Equatable {
        case loading
        case loaded(Meal)
        /// The meal no longer exists, such as after deleting it on another screen.
        case deleted
    }

    let mealID: Meal.ID
    private(set) var state = State.loading
    private(set) var isFavourite = false
    /// Set when changing the favourite failed.
    var favouriteFailed = false

    @ObservationIgnored private var favouriteID: SavedMeal.ID?
    @ObservationIgnored private let mealStore: any MealStoring
    @ObservationIgnored private let savedMealStore: any SavedMealStoring
    @ObservationIgnored private let now: () -> Date

    init(
        mealID: Meal.ID,
        mealStore: any MealStoring,
        savedMealStore: any SavedMealStoring,
        now: @escaping () -> Date = { .now }
    ) {
        self.mealID = mealID
        self.mealStore = mealStore
        self.savedMealStore = savedMealStore
        self.now = now
    }

    /// Follows the meal until the calling task is cancelled. Call from `.task`.
    func observe() async {
        for await meal in mealStore.mealUpdates(id: mealID) {
            state = meal.map(State.loaded) ?? .deleted
        }
    }

    /// Follows whether the meal is a favourite until the calling task is cancelled.
    func observeFavourite() async {
        for await savedMeals in savedMealStore.savedMealUpdates() {
            favouriteID = savedMeals.first { $0.sourceMealID == mealID }?.id
            isFavourite = favouriteID != nil
        }
    }

    /// Adds the meal to favourites, or removes it.
    func toggleFavourite() async {
        guard case .loaded(let meal) = state else { return }
        do {
            if let favouriteID {
                try await savedMealStore.delete(savedMealID: favouriteID)
            } else {
                let fallback = String(localized: .mealUnknownName)
                try await savedMealStore.save(SavedMeal(from: meal, fallbackName: fallback, now: now()))
            }
        } catch {
            Log.ui.error("Changing a favourite failed: \(error)")
            favouriteFailed = true
        }
    }
}
