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
    private var intervalObservers: [UUID: (DateInterval, AsyncStream<[Meal]>.Continuation)] = [:]
    private var saveError: (any Error)?

    /// Every interval passed to ``mealUpdates(in:)``, in call order.
    public private(set) var requestedIntervals: [DateInterval] = []
    /// How many times ``save(_:)`` succeeded.
    public private(set) var saveCount = 0

    /// Creates a store holding `meals`.
    public init(meals: [Meal] = []) {
        storedMeals = Dictionary(meals.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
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
    public func save(_ meal: Meal) throws -> Meal {
        if let saveError {
            throw saveError
        }
        var saved = meal
        saved.revision = (storedMeals[meal.id]?.revision ?? 0) + 1
        storedMeals[meal.id] = saved
        saveCount += 1
        notify()
        return saved
    }

    /// Removes the meal.
    public func delete(mealID: Meal.ID) {
        storedMeals[mealID] = nil
        notify()
    }

    /// The meals within `interval`, oldest first.
    public func meals(in interval: DateInterval) -> [Meal] {
        allMeals.filter { $0.loggedAt >= interval.start && $0.loggedAt < interval.end }
    }

    /// The meals within `interval`, now and after every change.
    public nonisolated func mealUpdates(in interval: DateInterval) -> AsyncStream<[Meal]> {
        let (stream, continuation) = AsyncStream.makeStream(of: [Meal].self, bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        continuation.onTermination = { _ in
            Task { await self.removeObserver(id) }
        }
        Task { await self.addObserver(id, interval: interval, continuation: continuation) }
        return stream
    }

    private func addObserver(_ id: UUID, interval: DateInterval, continuation: AsyncStream<[Meal]>.Continuation) {
        requestedIntervals.append(interval)
        intervalObservers[id] = (interval, continuation)
        continuation.yield(meals(in: interval))
    }

    private func removeObserver(_ id: UUID) {
        intervalObservers[id] = nil
    }

    private func notify() {
        for (interval, continuation) in intervalObservers.values {
            continuation.yield(meals(in: interval))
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
