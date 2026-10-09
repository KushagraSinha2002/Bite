import BiteDomain
import BitePersistence
import Foundation
import OSLog

/// The composition root: the only place that creates concrete services.
///
/// Features receive services through environment values typed as protocols
/// (see `AppEnvironment.swift`), so they never import `BitePersistence`.
struct AppDependencies {
    let mealStore: any MealStoring
    let savedMealStore: any SavedMealStoring
    let photoStore: any PhotoStoring
    let draftStore: any DraftStoring
    let preferences: AppPreferences
    /// Work to run once after launch, such as the photo orphan sweep.
    let startupMaintenance: @Sendable () async -> Void

    /// The running app: on-disk database, photo files and draft in the app container.
    static func live() throws -> AppDependencies {
        let photoStore = FilePhotoStore()
        let container = try BiteStore.makeContainer(.onDisk(BiteStore.defaultURL()))
        let mealStore = SwiftDataMealStore(container: container, photoStore: photoStore)
        return AppDependencies(
            mealStore: mealStore,
            savedMealStore: mealStore,
            photoStore: photoStore,
            draftStore: FileDraftStore(),
            preferences: AppPreferences(defaults: .standard),
            startupMaintenance: {
                do {
                    try await mealStore.removeOrphanedPhotos()
                } catch {
                    Log.persistence.error("Orphan photo sweep failed: \(error)")
                }
            }
        )
    }

    /// An empty in-memory store with photos and drafts in a temporary folder and fresh preferences.
    static func inMemory(defaultsSuiteName: String = UUID().uuidString) throws -> AppDependencies {
        let folder = URL.temporaryDirectory.appending(path: "Bite-\(UUID().uuidString)", directoryHint: .isDirectory)
        let photoStore = FilePhotoStore(
            directories: FilePhotoStore.Directories(
                originals: folder.appending(path: "Photos", directoryHint: .isDirectory),
                thumbnails: folder.appending(path: "Thumbnails", directoryHint: .isDirectory)
            )
        )
        let mealStore = SwiftDataMealStore(container: try BiteStore.makeContainer(.inMemory), photoStore: photoStore)
        let defaults = UserDefaults(suiteName: defaultsSuiteName) ?? .standard
        defaults.removePersistentDomain(forName: defaultsSuiteName)
        return AppDependencies(
            mealStore: mealStore,
            savedMealStore: mealStore,
            photoStore: photoStore,
            draftStore: FileDraftStore(folder: folder.appending(path: "Drafts", directoryHint: .isDirectory)),
            preferences: AppPreferences(defaults: defaults),
            startupMaintenance: {}
        )
    }

    /// UI tests: in-memory store and no ambient animations, so XCUITest sees an idle app.
    static func uiTesting(seedSampleMeals: Bool) throws -> AppDependencies {
        let base = try inMemory(defaultsSuiteName: "com.kushagrasinha.Bite.uiTesting")
        base.preferences.reduceBiteAnimations = true
        guard seedSampleMeals else { return base }
        let mealStore = base.mealStore
        let samples = Meal.previewSamples(now: .now)
        return AppDependencies(
            mealStore: mealStore,
            savedMealStore: base.savedMealStore,
            photoStore: base.photoStore,
            draftStore: base.draftStore,
            preferences: base.preferences,
            startupMaintenance: {
                for meal in samples {
                    _ = try? await mealStore.save(meal)
                }
            }
        )
    }

    /// Previews: in-memory store, optionally seeded with today's sample meals.
    static func preview(seeded: Bool) async throws -> AppDependencies {
        let dependencies = try inMemory()
        if seeded {
            for meal in Meal.previewSamples(now: .now) {
                try await dependencies.mealStore.save(meal)
            }
        }
        return dependencies
    }
}
