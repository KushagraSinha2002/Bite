import BiteDomain
import Foundation
import SwiftData
import Testing

@testable import BitePersistence

struct SwiftDataMealStoreTests {
    private let temporary: TemporaryDirectory
    private let photoStore: FilePhotoStore
    private let store: SwiftDataMealStore
    private let day = DateInterval(start: Date(timeIntervalSince1970: 1_791_500_000), duration: 86_400)

    init() throws {
        temporary = try TemporaryDirectory()
        photoStore = FilePhotoStore(directories: temporary.photoDirectories)
        store = SwiftDataMealStore(container: try BiteStore.makeContainer(.inMemory), photoStore: photoStore)
    }

    private func sampleMeal(at offset: TimeInterval = 3600, name: String? = "Dal chawal") -> Meal {
        Meal(
            loggedAt: day.start.addingTimeInterval(offset),
            name: name,
            category: .food,
            tags: ["Lunch"],
            notes: "Extra ghee",
            source: .camera,
            items: [
                MealItem(
                    position: 0,
                    name: "Rice",
                    portion: Portion(amount: 180, unit: .gram, label: "one bowl"),
                    nutrition: Nutrition(calories: 230, protein: 4, carbohydrates: 50, fat: 0.5),
                    estimatedNutrition: Nutrition(calories: 260, protein: 5, carbohydrates: 56, fat: 0.6),
                    identityConfidence: Confidence(0.9),
                    portionConfidence: Confidence(0.6),
                    provenance: .user
                ),
                MealItem(
                    position: 1,
                    name: "Dal",
                    portion: Portion(label: "one katori"),
                    nutrition: Nutrition(calories: 150, protein: 9, carbohydrates: 20, fat: 4),
                    provenance: .database
                ),
            ],
            overallConfidence: Confidence(0.7)
        )
    }

    @Test func saveThenFetchRoundTripsEveryField() async throws {
        let meal = sampleMeal()

        let saved = try await store.save(meal)
        let fetched = try await store.meals(in: day)

        #expect(fetched == [saved])
        var expected = meal
        expected.revision = saved.revision
        expected.updatedAt = saved.updatedAt
        #expect(saved == expected)
    }

    @Test func revisionIncrementsOnEverySave() async throws {
        var meal = try await store.save(sampleMeal())
        #expect(meal.revision == 1)

        meal.notes = "Less ghee"
        meal = try await store.save(meal)
        #expect(meal.revision == 2)

        let stale = sampleMeal()
        let overwritten = try await store.save(Meal(id: meal.id, loggedAt: stale.loggedAt, revision: 0))
        #expect(overwritten.revision == 3)
    }

    @Test func updatedAtUsesInjectedClock() async throws {
        let fixed = Date(timeIntervalSince1970: 1_800_000_000)
        let clocked = SwiftDataMealStore(
            container: try BiteStore.makeContainer(.inMemory),
            photoStore: photoStore,
            now: { fixed }
        )
        let saved = try await clocked.save(sampleMeal())
        #expect(saved.updatedAt == fixed)
    }

    @Test func itemsAreInsertedUpdatedAndRemovedById() async throws {
        var meal = try await store.save(sampleMeal())
        let riceID = meal.items[0].id

        meal.items.removeLast()
        meal.items[0].name = "Brown rice"
        meal.items.append(MealItem(position: 1, name: "Curd", nutrition: Nutrition(calories: 60)))
        _ = try await store.save(meal)

        let fetched = try #require(try await store.meals(in: day).first)
        #expect(fetched.items.map(\.name) == ["Brown rice", "Curd"])
        #expect(fetched.items.first?.id == riceID)
    }

    @Test func mealsAreFilteredByIntervalAndSortedOldestFirst() async throws {
        let dinner = try await store.save(sampleMeal(at: 20 * 3600, name: "Dinner"))
        let breakfast = try await store.save(sampleMeal(at: 8 * 3600, name: "Breakfast"))
        _ = try await store.save(sampleMeal(at: 86_400, name: "Tomorrow"))
        _ = try await store.save(sampleMeal(at: -1, name: "Yesterday"))

        #expect(try await store.meals(in: day) == [breakfast, dinner])
    }

    @Test func unknownMealKeepsNilName() async throws {
        _ = try await store.save(sampleMeal(name: nil))
        #expect(try await store.meals(in: day).first?.isUnknown == true)
    }

    @Test func deleteRemovesMealAndItsPhotoFiles() async throws {
        var meal = sampleMeal()
        let photo = try await photoStore.save(
            try TestImage.jpeg(width: 300, height: 200), mealID: meal.id, role: .primary)
        meal.photos = [photo]
        let saved = try await store.save(meal)
        #expect(saved.photos == [photo])
        let original = await photoStore.originalURL(for: photo)

        try await store.delete(mealID: meal.id)

        #expect(try await store.meals(in: day).isEmpty)
        #expect(!FileManager.default.exists(original))
    }

    @Test func deletingMissingMealIsNotAnError() async throws {
        try await store.delete(mealID: UUID())
    }

    @Test func orphanSweepRemovesFilesOfMissingMeals() async throws {
        var meal = sampleMeal()
        let kept = try await photoStore.save(
            try TestImage.jpeg(width: 100, height: 100), mealID: meal.id, role: .primary)
        meal.photos = [kept]
        _ = try await store.save(meal)
        let orphan = try await photoStore.save(
            try TestImage.jpeg(width: 100, height: 100), mealID: UUID(), role: .primary)

        try await store.removeOrphanedPhotos()

        #expect(FileManager.default.exists(await photoStore.originalURL(for: kept)))
        #expect(!FileManager.default.exists(await photoStore.originalURL(for: orphan)))
    }

    @Test(.timeLimit(.minutes(1)))
    func mealUpdatesEmitsCurrentStateThenEveryChange() async throws {
        var updates = store.mealUpdates(in: day).makeAsyncIterator()
        let initial = await updates.next()
        #expect(initial == [])

        let saved = try await store.save(sampleMeal())
        let afterSave = await updates.next()
        #expect(afterSave == [saved])

        try await store.delete(mealID: saved.id)
        let afterDelete = await updates.next()
        #expect(afterDelete == [])
    }

    @Test func onDiskStoreSurvivesReopening() async throws {
        let url = temporary.url.appending(path: "Bite.store", directoryHint: .notDirectory)
        let saved = try await SwiftDataMealStore(
            container: try BiteStore.makeContainer(.onDisk(url)),
            photoStore: photoStore
        ).save(sampleMeal())

        let reopened = SwiftDataMealStore(container: try BiteStore.makeContainer(.onDisk(url)), photoStore: photoStore)

        #expect(try await reopened.meals(in: day) == [saved])
    }
}
