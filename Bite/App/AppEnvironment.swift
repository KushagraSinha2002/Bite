import BiteDomain
import OSLog
import SwiftUI

extension EnvironmentValues {
    /// Reads and writes meals. Set by `dependencies(_:)`.
    @Entry var mealStore: any MealStoring = UnconfiguredStore()
    /// Reads and writes favourites. Set by `dependencies(_:)`.
    @Entry var savedMealStore: any SavedMealStoring = UnconfiguredStore()
    /// Stores meal photos. Set by `dependencies(_:)`.
    @Entry var photoStore: any PhotoStoring = UnconfiguredStore()
    /// Keeps the unsaved draft for recovery. Set by `dependencies(_:)`.
    @Entry var draftStore: any DraftStoring = UnconfiguredStore()
}

extension View {
    /// Injects every service from the composition root into the environment.
    func dependencies(_ dependencies: AppDependencies) -> some View {
        environment(\.mealStore, dependencies.mealStore)
            .environment(\.savedMealStore, dependencies.savedMealStore)
            .environment(\.photoStore, dependencies.photoStore)
            .environment(\.draftStore, dependencies.draftStore)
            .environment(dependencies.preferences)
    }
}

/// Thrown by the environment defaults when a view runs without ``AppDependencies``.
struct DependencyNotConfiguredError: Error {}

/// Default for the store environment values; fails loudly in logs instead of crashing.
nonisolated struct UnconfiguredStore {
    private func fail<Value>() throws -> Value {
        Log.app.fault("Store used without AppDependencies")
        throw DependencyNotConfiguredError()
    }

    private func finishedStream<Value>() -> AsyncStream<Value> {
        Log.app.fault("Store used without AppDependencies")
        return AsyncStream { $0.finish() }
    }
}

nonisolated extension UnconfiguredStore: MealStoring {
    func save(_ meal: Meal) async throws -> Meal { try fail() }
    func delete(mealID: Meal.ID) async throws { try fail() as Void }
    func meals(in interval: DateInterval) async throws -> [Meal] { try fail() }
    func mealUpdates(in interval: DateInterval) -> AsyncStream<[Meal]> { finishedStream() }
    func meal(id: Meal.ID) async throws -> Meal? { try fail() }
    func mealUpdates(id: Meal.ID) -> AsyncStream<Meal?> { finishedStream() }
    func latestItem(withBarcode barcode: Barcode) async throws -> MealItem? { try fail() }
    func earliestLoggedAt() async throws -> Date? { try fail() }
}

nonisolated extension UnconfiguredStore: SavedMealStoring {
    func save(_ savedMeal: SavedMeal) async throws -> SavedMeal { try fail() }
    func delete(savedMealID: SavedMeal.ID) async throws { try fail() as Void }
    func savedMeals() async throws -> [SavedMeal] { try fail() }
    func savedMealUpdates() -> AsyncStream<[SavedMeal]> { finishedStream() }
}

nonisolated extension UnconfiguredStore: PhotoStoring {
    func save(_ imageData: Data, mealID: Meal.ID, role: PhotoRole) async throws -> MealPhoto { try fail() }
    func thumbnailURL(for photo: MealPhoto) async throws -> URL { try fail() }
    func imageURL(for photo: MealPhoto) async throws -> URL { try fail() }
    func deletePhoto(_ photo: MealPhoto) async throws { try fail() as Void }
    func deletePhotos(for mealID: Meal.ID) async throws { try fail() as Void }
    func removeOrphans(keeping mealIDs: Set<Meal.ID>) async throws { try fail() as Void }
}

nonisolated extension UnconfiguredStore: DraftStoring {
    func saveDraft(_ draft: MealDraft) async throws { try fail() as Void }
    func loadDraft() async throws -> StoredDraft? { try fail() }
    func clearDraft() async throws { try fail() as Void }
}
