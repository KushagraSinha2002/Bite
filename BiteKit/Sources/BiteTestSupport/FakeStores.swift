import BiteDomain
import Foundation

/// An error tests inject into fakes.
public struct FakeError: Error, Equatable {
    /// Creates the error.
    public init() {}
}

/// An in-memory ``MealStoring`` that behaves like the real store: saves bump the revision
/// and every change is pushed to open update streams.
public actor FakeMealStore: MealStoring {
    private var storedMeals: [Meal.ID: Meal]
    private var observers: [UUID: @Sendable (isolated FakeMealStore) -> Void] = [:]
    private var saveError: (any Error)?
    private let photoStore: FakePhotoStore?

    /// Every interval passed to ``mealUpdates(in:)``, in call order.
    public private(set) var requestedIntervals: [DateInterval] = []
    /// How many times ``save(_:)`` succeeded.
    public private(set) var saveCount = 0

    /// Creates a store holding `meals`.
    ///
    /// - Parameter photoStore: Receives photo deletions on delete and on edits that remove photos.
    public init(meals: [Meal] = [], photoStore: FakePhotoStore? = nil) {
        storedMeals = Dictionary(meals.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        self.photoStore = photoStore
    }

    /// Makes every following ``save(_:)`` throw `error`, or succeed again when `nil`.
    public func failSaves(with error: (any Error)?) {
        saveError = error
    }

    /// Every stored meal, oldest first.
    public var allMeals: [Meal] {
        storedMeals.values.sorted { $0.loggedAt < $1.loggedAt }
    }

    /// Stores `meal` with its revision bumped, or throws the injected error.
    @discardableResult
    public func save(_ meal: Meal) async throws -> Meal {
        if let saveError {
            throw saveError
        }
        let previousPhotos = storedMeals[meal.id]?.photos ?? []
        var saved = meal
        saved.revision = (storedMeals[meal.id]?.revision ?? 0) + 1
        storedMeals[meal.id] = saved
        saveCount += 1
        notify()
        let keptIDs = Set(meal.photos.map(\.id))
        for photo in previousPhotos where !keptIDs.contains(photo.id) {
            await photoStore?.deletePhoto(photo)
        }
        return saved
    }

    /// Removes the meal.
    public func delete(mealID: Meal.ID) async {
        storedMeals[mealID] = nil
        notify()
        await photoStore?.deletePhotos(for: mealID)
    }

    /// The meals within `interval`, oldest first.
    public func meals(in interval: DateInterval) -> [Meal] {
        allMeals.filter { $0.loggedAt >= interval.start && $0.loggedAt < interval.end }
    }

    /// The meals within `interval`, now and after every change.
    public nonisolated func mealUpdates(in interval: DateInterval) -> AsyncStream<[Meal]> {
        observe(recording: interval) { store in store.meals(in: interval) }
    }

    /// One meal.
    public func meal(id: Meal.ID) -> Meal? {
        storedMeals[id]
    }

    /// One meal, now and after every change.
    public nonisolated func mealUpdates(id: Meal.ID) -> AsyncStream<Meal?> {
        observe(recording: nil) { store in store.meal(id: id) }
    }

    /// The item with `barcode` from the most recently logged meal.
    public func latestItem(withBarcode barcode: Barcode) -> MealItem? {
        allMeals.reversed().lazy.compactMap { $0.items.first { $0.barcode == barcode } }.first
    }

    /// When the oldest meal was logged.
    public func earliestLoggedAt() -> Date? {
        allMeals.first?.loggedAt
    }

    private nonisolated func observe<Value: Sendable>(
        recording interval: DateInterval?,
        _ read: @escaping @Sendable (isolated FakeMealStore) -> Value
    ) -> AsyncStream<Value> {
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self, bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        continuation.onTermination = { _ in
            Task { await self.removeObserver(id) }
        }
        Task {
            await self.addObserver(id, interval: interval) { store in continuation.yield(read(store)) }
        }
        return stream
    }

    private func addObserver(
        _ id: UUID,
        interval: DateInterval?,
        _ refresh: @escaping @Sendable (isolated FakeMealStore) -> Void
    ) {
        if let interval {
            requestedIntervals.append(interval)
        }
        observers[id] = refresh
        refresh(self)
    }

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }

    private func notify() {
        for refresh in observers.values {
            refresh(self)
        }
    }
}

/// An in-memory ``PhotoStoring`` that records what was saved and deleted.
public actor FakePhotoStore: PhotoStoring {
    private var saveError: (any Error)?

    /// Image data by photo, for every photo currently stored.
    public private(set) var storedData: [MealPhoto.ID: Data] = [:]
    /// Meals whose photos were deleted, in call order.
    public private(set) var deletedMealIDs: [Meal.ID] = []
    /// Single photos that were deleted, in call order.
    public private(set) var deletedPhotos: [MealPhoto] = []

    /// Creates an empty store.
    public init() {}

    /// Makes every following ``save(_:mealID:role:)`` throw `error`, or succeed again when `nil`.
    public func failSaves(with error: (any Error)?) {
        saveError = error
    }

    /// Records the photo, or throws the injected error.
    public func save(_ imageData: Data, mealID: Meal.ID, role: PhotoRole) throws -> MealPhoto {
        if let saveError {
            throw saveError
        }
        let photo = MealPhoto(mealID: mealID, fileName: "\(UUID().uuidString).jpg", role: role)
        storedData[photo.id] = imageData
        return photo
    }

    /// A file URL that does not exist; views fall back to their placeholder.
    public func thumbnailURL(for photo: MealPhoto) -> URL {
        URL.temporaryDirectory.appending(path: "FakePhotoStore/\(photo.fileName)", directoryHint: .notDirectory)
    }

    /// A file URL that does not exist; views fall back to their placeholder.
    public func imageURL(for photo: MealPhoto) -> URL {
        thumbnailURL(for: photo)
    }

    /// Records the deletion and forgets the photo's data.
    public func deletePhoto(_ photo: MealPhoto) {
        deletedPhotos.append(photo)
        storedData[photo.id] = nil
    }

    /// Records the deletion.
    public func deletePhotos(for mealID: Meal.ID) {
        deletedMealIDs.append(mealID)
    }

    /// Does nothing.
    public func removeOrphans(keeping mealIDs: Set<Meal.ID>) {}
}

/// An in-memory ``SavedMealStoring``.
public actor FakeSavedMealStore: SavedMealStoring {
    private var stored: [SavedMeal.ID: SavedMeal]
    private var observers: [UUID: AsyncStream<[SavedMeal]>.Continuation] = [:]

    /// Creates a store holding `savedMeals`.
    public init(savedMeals: [SavedMeal] = []) {
        stored = Dictionary(savedMeals.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
    }

    /// Stores `savedMeal`.
    @discardableResult
    public func save(_ savedMeal: SavedMeal) -> SavedMeal {
        stored[savedMeal.id] = savedMeal
        notify()
        return savedMeal
    }

    /// Removes the saved meal.
    public func delete(savedMealID: SavedMeal.ID) {
        stored[savedMealID] = nil
        notify()
    }

    /// Every saved meal, alphabetically.
    public func savedMeals() -> [SavedMeal] {
        stored.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Every saved meal, now and after every change.
    public nonisolated func savedMealUpdates() -> AsyncStream<[SavedMeal]> {
        let (stream, continuation) = AsyncStream.makeStream(
            of: [SavedMeal].self, bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        continuation.onTermination = { _ in
            Task { await self.removeObserver(id) }
        }
        Task { await self.addObserver(id, continuation: continuation) }
        return stream
    }

    private func addObserver(_ id: UUID, continuation: AsyncStream<[SavedMeal]>.Continuation) {
        observers[id] = continuation
        continuation.yield(savedMeals())
    }

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }

    private func notify() {
        let current = savedMeals()
        for continuation in observers.values {
            continuation.yield(current)
        }
    }
}

/// An in-memory ``DraftStoring``.
public actor FakeDraftStore: DraftStoring {
    private let now: @Sendable () -> Date

    /// The stored draft, if any.
    public private(set) var stored: StoredDraft?

    /// Creates a store, optionally holding a draft.
    public init(stored: StoredDraft? = nil, now: @escaping @Sendable () -> Date = { .now }) {
        self.stored = stored
        self.now = now
    }

    /// Stores `draft` with the current time.
    public func saveDraft(_ draft: MealDraft) {
        stored = StoredDraft(draft: draft, savedAt: now())
    }

    /// The stored draft.
    public func loadDraft() -> StoredDraft? {
        stored
    }

    /// Removes the stored draft.
    public func clearDraft() {
        stored = nil
    }
}
