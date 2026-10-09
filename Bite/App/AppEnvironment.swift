import BiteDomain
import OSLog
import SwiftUI

extension EnvironmentValues {
    /// Reads and writes meals. Set by `dependencies(_:)`.
    @Entry var mealStore: any MealStoring = UnconfiguredMealStore()
    /// Stores meal photos. Set by `dependencies(_:)`.
    @Entry var photoStore: any PhotoStoring = UnconfiguredPhotoStore()
}

extension View {
    /// Injects every service from the composition root into the environment.
    func dependencies(_ dependencies: AppDependencies) -> some View {
        environment(\.mealStore, dependencies.mealStore)
            .environment(\.photoStore, dependencies.photoStore)
            .environment(dependencies.preferences)
    }
}

/// Thrown by the environment defaults when a view runs without ``AppDependencies``.
struct DependencyNotConfiguredError: Error {}

/// Default for ``EnvironmentValues/mealStore``; fails loudly in logs instead of crashing.
nonisolated struct UnconfiguredMealStore: MealStoring {
    func save(_ meal: Meal) async throws -> Meal {
        Log.app.fault("mealStore used without AppDependencies")
        throw DependencyNotConfiguredError()
    }

    func delete(mealID: Meal.ID) async throws {
        Log.app.fault("mealStore used without AppDependencies")
        throw DependencyNotConfiguredError()
    }

    func meals(in interval: DateInterval) async throws -> [Meal] {
        Log.app.fault("mealStore used without AppDependencies")
        throw DependencyNotConfiguredError()
    }

    func mealUpdates(in interval: DateInterval) -> AsyncStream<[Meal]> {
        Log.app.fault("mealStore used without AppDependencies")
        return AsyncStream { $0.finish() }
    }
}

/// Default for ``EnvironmentValues/photoStore``; fails loudly in logs instead of crashing.
nonisolated struct UnconfiguredPhotoStore: PhotoStoring {
    func save(_ imageData: Data, mealID: Meal.ID, role: PhotoRole) async throws -> MealPhoto {
        Log.app.fault("photoStore used without AppDependencies")
        throw DependencyNotConfiguredError()
    }

    func thumbnailURL(for photo: MealPhoto) async throws -> URL {
        Log.app.fault("photoStore used without AppDependencies")
        throw DependencyNotConfiguredError()
    }

    func deletePhotos(for mealID: Meal.ID) async throws {
        Log.app.fault("photoStore used without AppDependencies")
        throw DependencyNotConfiguredError()
    }

    func removeOrphans(keeping mealIDs: Set<Meal.ID>) async throws {
        Log.app.fault("photoStore used without AppDependencies")
        throw DependencyNotConfiguredError()
    }
}
