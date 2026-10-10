import BiteDomain
import OSLog
import SwiftUI

extension EnvironmentValues {
    /// Reads and writes meals. Set by `dependencies(_:)`.
    @Entry var mealStore: any MealStoring = UnconfiguredService()
    /// Reads and writes favourites. Set by `dependencies(_:)`.
    @Entry var savedMealStore: any SavedMealStoring = UnconfiguredService()
    /// Stores meal photos. Set by `dependencies(_:)`.
    @Entry var photoStore: any PhotoStoring = UnconfiguredService()
    /// Keeps the unsaved draft for recovery. Set by `dependencies(_:)`.
    @Entry var draftStore: any DraftStoring = UnconfiguredService()
    /// Turns captures into drafts. Set by `dependencies(_:)`.
    @Entry var mealAnalyzer: any MealAnalyzing = UnconfiguredService()
    /// Transcribes spoken descriptions. Set by `dependencies(_:)`.
    @Entry var speechTranscriber: any SpeechTranscribing = UnconfiguredService()
    /// Makes the capture sheet's camera. Set by `dependencies(_:)`.
    @Entry var cameraFactory = CameraFactory { CameraController() }
    /// Stores weighed benchmark meals for the Debug benchmark screen. Set by `dependencies(_:)`.
    @Entry var benchmarkStore: any BenchmarkStoring = UnconfiguredService()
    /// Runs recognizer variants over the benchmark on this device. Set by `dependencies(_:)`.
    @Entry var benchmarkRunner: any BenchmarkRunning = UnconfiguredService()
    /// Whether Settings offers the Private Cloud Compute second look. Set by `dependencies(_:)`.
    @Entry var offersPrivateCloudCompute = false
}

/// Makes a camera for each capture sheet, so previews and UI tests can use a fake.
nonisolated struct CameraFactory: Sendable {
    let make: @MainActor @Sendable () -> any CameraControlling
}

extension View {
    /// Injects every service from the composition root into the environment.
    func dependencies(_ dependencies: AppDependencies) -> some View {
        environment(\.mealStore, dependencies.mealStore)
            .environment(\.savedMealStore, dependencies.savedMealStore)
            .environment(\.photoStore, dependencies.photoStore)
            .environment(\.draftStore, dependencies.draftStore)
            .environment(\.mealAnalyzer, dependencies.mealAnalyzer)
            .environment(\.speechTranscriber, dependencies.speechTranscriber)
            .environment(\.cameraFactory, dependencies.cameraFactory)
            .environment(\.benchmarkStore, AppDependencies.benchmarkStore)
            .environment(\.benchmarkRunner, AppDependencies.benchmarkRunner)
            .environment(\.offersPrivateCloudCompute, dependencies.offersPrivateCloudCompute)
            .environment(dependencies.preferences)
    }
}

/// Thrown by the environment defaults when a view runs without ``AppDependencies``.
struct DependencyNotConfiguredError: Error {}

/// Default for the service environment values; fails loudly in logs instead of crashing.
nonisolated struct UnconfiguredService {
    private func fail<Value>() throws -> Value {
        Log.app.fault("Service used without AppDependencies")
        throw DependencyNotConfiguredError()
    }

    private func finishedStream<Value>() -> AsyncStream<Value> {
        Log.app.fault("Service used without AppDependencies")
        return AsyncStream { $0.finish() }
    }
}

nonisolated extension UnconfiguredService: MealStoring {
    func save(_ meal: Meal) async throws -> Meal { try fail() }
    func delete(mealID: Meal.ID) async throws { try fail() as Void }
    func meals(in interval: DateInterval) async throws -> [Meal] { try fail() }
    func mealUpdates(in interval: DateInterval) -> AsyncStream<[Meal]> { finishedStream() }
    func meal(id: Meal.ID) async throws -> Meal? { try fail() }
    func mealUpdates(id: Meal.ID) -> AsyncStream<Meal?> { finishedStream() }
    func latestItem(withBarcode barcode: Barcode) async throws -> MealItem? { try fail() }
    func earliestLoggedAt() async throws -> Date? { try fail() }
}

nonisolated extension UnconfiguredService: SavedMealStoring {
    func save(_ savedMeal: SavedMeal) async throws -> SavedMeal { try fail() }
    func delete(savedMealID: SavedMeal.ID) async throws { try fail() as Void }
    func savedMeals() async throws -> [SavedMeal] { try fail() }
    func savedMealUpdates() -> AsyncStream<[SavedMeal]> { finishedStream() }
}

nonisolated extension UnconfiguredService: PhotoStoring {
    func save(_ imageData: Data, mealID: Meal.ID, role: PhotoRole) async throws -> MealPhoto { try fail() }
    func thumbnailURL(for photo: MealPhoto) async throws -> URL { try fail() }
    func imageURL(for photo: MealPhoto) async throws -> URL { try fail() }
    func deletePhoto(_ photo: MealPhoto) async throws { try fail() as Void }
    func deletePhotos(for mealID: Meal.ID) async throws { try fail() as Void }
    func removeOrphans(keeping mealIDs: Set<Meal.ID>) async throws { try fail() as Void }
}

nonisolated extension UnconfiguredService: DraftStoring {
    func saveDraft(_ draft: MealDraft) async throws { try fail() as Void }
    func loadDraft() async throws -> StoredDraft? { try fail() }
    func clearDraft() async throws { try fail() as Void }
}

nonisolated extension UnconfiguredService: MealAnalyzing {
    func analyze(_ input: MealInput) async throws(AnalysisError) -> MealDraft {
        Log.app.fault("Service used without AppDependencies")
        throw .serviceUnavailable
    }
}

nonisolated extension UnconfiguredService: BenchmarkStoring {
    func meals() throws -> [BenchmarkMeal] { try fail() }
    func save(_ meal: BenchmarkMeal, photos: [String: Data]) throws { try fail() as Void }
    func delete(_ mealID: BenchmarkMeal.ID) throws { try fail() as Void }
    func writeManifest() throws -> URL { try fail() }
}

nonisolated extension UnconfiguredService: BenchmarkRunning {
    var variants: [String] { [] }
    func run(
        variant: String, angle: BenchmarkMeal.Angle, device: String,
        progress: @escaping @Sendable (Int, Int) -> Void
    ) async throws -> String { try fail() }
}

nonisolated extension UnconfiguredService: SpeechTranscribing {
    func availability(for locale: Locale) async -> SpeechAvailability { .unsupported }
    func requestAccess() async -> SpeechAvailability { .unsupported }
    func transcribe(locale: Locale) -> AsyncThrowingStream<TranscriptionEvent, any Error> {
        AsyncThrowingStream { $0.finish(throwing: SpeechError.unsupportedLocale) }
    }
    func finish() async {}
}
