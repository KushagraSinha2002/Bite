import BiteDomain
import Foundation
import SwiftData

/// The live ``MealStoring`` implementation, backed by SwiftData.
///
/// An actor owns one `ModelContext`, created lazily on first use so it never runs on the
/// main thread. Only value types (``Meal``) cross the actor boundary.
public actor SwiftDataMealStore: MealStoring {
    private struct Observer {
        let interval: DateInterval
        let continuation: AsyncStream<[Meal]>.Continuation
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
    ///   - photoStore: Deletes a meal's photo files after the meal is deleted.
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
    @discardableResult
    public func save(_ meal: Meal) throws -> Meal {
        let existing = try entity(id: meal.id)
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
        try context.save()

        notifyObservers()
        return entity.domainValue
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
        let (stream, continuation) = AsyncStream.makeStream(of: [Meal].self, bufferingPolicy: .bufferingNewest(1))
        let observerID = UUID()
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeObserver(observerID) }
        }
        Task { await self.addObserver(observerID, interval: interval, continuation: continuation) }
        return stream
    }

    // MARK: Maintenance

    /// Deletes photo files whose meal no longer exists. Call once at launch.
    ///
    /// Covers a crash between deleting a meal and deleting its files.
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

    private func addObserver(_ id: UUID, interval: DateInterval, continuation: AsyncStream<[Meal]>.Continuation) {
        observers[id] = Observer(interval: interval, continuation: continuation)
        if let meals = try? meals(in: interval) {
            continuation.yield(meals)
        }
    }

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }

    private func notifyObservers() {
        for observer in observers.values {
            if let meals = try? meals(in: observer.interval) {
                observer.continuation.yield(meals)
            }
        }
    }
}
