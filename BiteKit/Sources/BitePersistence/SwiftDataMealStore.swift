import BiteDomain
import Foundation
import SwiftData

/// The live ``MealStoring`` and ``SavedMealStoring`` implementation, backed by SwiftData.
///
/// An actor owns one `ModelContext`, created lazily on first use so it never runs on the
/// main thread. Only value types (``Meal``, ``SavedMeal``) cross the actor boundary.
public actor SwiftDataMealStore: MealStoring, SavedMealStoring {
    /// An open update stream. `refresh` re-reads its value and yields it.
    private struct Observer {
        let refresh: @Sendable (isolated SwiftDataMealStore) -> Void
    }

    private let container: ModelContainer
    private let photoStore: any PhotoStoring
    private let now: @Sendable () -> Date
    private var lazyContext: ModelContext?
    private var observers: [UUID: Observer] = [:]

    /// Creates a store.
    ///
    /// - Parameters:
    ///   - container: A container from ``BiteStore/makeContainer(_:)``.
    ///   - photoStore: Deletes a meal's photo files after the meal is deleted or a photo is removed.
    ///   - now: The clock used for ``Meal/updatedAt``; injectable for tests.
    public init(
        container: ModelContainer,
        photoStore: any PhotoStoring,
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.container = container
        self.photoStore = photoStore
        self.now = now
    }

    private var context: ModelContext {
        if let lazyContext {
            return lazyContext
        }
        let context = ModelContext(container)
        context.autosaveEnabled = false
        lazyContext = context
        return context
    }

    // MARK: MealStoring

    /// Inserts or updates `meal`, setting its revision to the stored revision plus one.
    ///
    /// After the save, files of photos the meal no longer lists are deleted. A failure there
    /// leaves orphans for the launch sweep instead of failing the save.
    @discardableResult
    public func save(_ meal: Meal) async throws -> Meal {
        let existing = try entity(id: meal.id)
        let previousPhotos = existing.map { $0.domainValue.photos } ?? []
        var saved = meal
        saved.revision = (existing?.revision ?? 0) + 1
        saved.updatedAt = now()

        let entity: MealEntity
        if let existing {
            entity = existing
        } else {
            entity = MealEntity(id: meal.id)
            context.insert(entity)
        }
        entity.apply(saved, in: context)
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        let result = entity.domainValue
        notifyObservers()

        let keptPhotoIDs = Set(meal.photos.map(\.id))
        for photo in previousPhotos where !keptPhotoIDs.contains(photo.id) {
            try? await photoStore.deletePhoto(photo)
        }
        return result
    }

    /// Deletes the meal (cascading to its rows) and saves, then deletes its photo files.
    public func delete(mealID: Meal.ID) async throws {
        if let entity = try entity(id: mealID) {
            context.delete(entity)
            try context.save()
            notifyObservers()
        }
        try await photoStore.deletePhotos(for: mealID)
    }

    /// The meals logged within `interval` (start inclusive, end exclusive), oldest first.
    public func meals(in interval: DateInterval) throws -> [Meal] {
        let start = interval.start
        let end = interval.end
        let descriptor = FetchDescriptor<MealEntity>(
            predicate: #Predicate { $0.loggedAt >= start && $0.loggedAt < end },
            sortBy: [SortDescriptor(\.loggedAt)]
        )
        return try context.fetch(descriptor).map(\.domainValue)
    }

    /// The meals within `interval`, emitted now and after every save or delete through this store.
    ///
    /// Only the newest value is buffered; a slow consumer skips intermediate states.
    public nonisolated func mealUpdates(in interval: DateInterval) -> AsyncStream<[Meal]> {
        observe { store in try store.meals(in: interval) }
    }

    /// One meal, or `nil`.
    public func meal(id: Meal.ID) throws -> Meal? {
        try entity(id: id)?.domainValue
    }

    /// One meal, emitted now and after every change; `nil` once it is deleted.
    public nonisolated func mealUpdates(id: Meal.ID) -> AsyncStream<Meal?> {
        observe { store in try store.meal(id: id) }
    }

    /// The item with `barcode` from the most recently logged meal.
    public func latestItem(withBarcode barcode: Barcode) throws -> MealItem? {
        let code: String? = barcode.gtin13
        let descriptor = FetchDescriptor<MealItemEntity>(predicate: #Predicate { $0.barcode == code })
        return try context.fetch(descriptor)
            .max { ($0.meal?.loggedAt ?? .distantPast) < ($1.meal?.loggedAt ?? .distantPast) }?
            .domainValue
    }

    /// When the oldest meal was logged.
    public func earliestLoggedAt() throws -> Date? {
        var descriptor = FetchDescriptor<MealEntity>(sortBy: [SortDescriptor(\.loggedAt)])
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first?.loggedAt
    }

    // MARK: SavedMealStoring

    /// Inserts or updates a saved meal.
    @discardableResult
    public func save(_ savedMeal: SavedMeal) throws -> SavedMeal {
        let id = savedMeal.id
        var descriptor = FetchDescriptor<SavedMealEntity>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        let entity: SavedMealEntity
        if let existing = try context.fetch(descriptor).first {
            entity = existing
        } else {
            entity = SavedMealEntity(id: id)
            context.insert(entity)
        }
        var updated = savedMeal
        updated.updatedAt = now()
        entity.apply(updated, in: context)
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        notifyObservers()
        return entity.domainValue
    }

    /// Deletes a saved meal.
    public func delete(savedMealID: SavedMeal.ID) throws {
        var descriptor = FetchDescriptor<SavedMealEntity>(predicate: #Predicate { $0.id == savedMealID })
        descriptor.fetchLimit = 1
        guard let entity = try context.fetch(descriptor).first else { return }
        context.delete(entity)
        try context.save()
        notifyObservers()
    }

    /// Every saved meal, alphabetically by name.
    public func savedMeals() throws -> [SavedMeal] {
        try context.fetch(FetchDescriptor<SavedMealEntity>())
            .map(\.domainValue)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Every saved meal, emitted now and after every change.
    public nonisolated func savedMealUpdates() -> AsyncStream<[SavedMeal]> {
        observe { store in try store.savedMeals() }
    }

    // MARK: Maintenance

    /// Deletes photo files whose meal no longer exists. Call once at launch.
    ///
    /// Covers a crash between deleting a meal and deleting its files, or between writing a
    /// new meal's photos and saving the meal.
    public func removeOrphanedPhotos() async throws {
        let ids = try context.fetch(FetchDescriptor<MealEntity>()).map(\.id)
        try await photoStore.removeOrphans(keeping: Set(ids))
    }

    // MARK: Private

    private func entity(id: UUID) throws -> MealEntity? {
        var descriptor = FetchDescriptor<MealEntity>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// A stream that yields `read()` now and after every change. Read failures skip a value.
    private nonisolated func observe<Value: Sendable>(
        _ read: @escaping @Sendable (isolated SwiftDataMealStore) throws -> Value
    ) -> AsyncStream<Value> {
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self, bufferingPolicy: .bufferingNewest(1))
        let observerID = UUID()
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeObserver(observerID) }
        }
        Task {
            await self.addObserver(
                observerID,
                Observer { store in
                    do {
                        continuation.yield(try read(store))
                    } catch {
                        // Keep the last value; the next change retries.
                    }
                }
            )
        }
        return stream
    }

    private func addObserver(_ id: UUID, _ observer: Observer) {
        observers[id] = observer
        observer.refresh(self)
    }

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }

    private func notifyObservers() {
        for observer in observers.values {
            observer.refresh(self)
        }
    }
}
