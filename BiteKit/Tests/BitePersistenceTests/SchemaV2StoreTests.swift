import BiteDomain
import BiteTestSupport
import Foundation
import SwiftData
import Testing

@testable import BitePersistence

struct SchemaMigrationTests {
    @Test func versionOneStoreOpensAsVersionTwoWithValuesKept() async throws {
        let temporary = try TemporaryDirectory()
        let url = temporary.url.appending(path: "Bite.store", directoryHint: .notDirectory)
        let mealID = UUID()
        let loggedAt = Date(timeIntervalSince1970: 1_791_500_000)

        do {
            let schema = Schema(versionedSchema: BiteSchemaV1.self)
            let container = try ModelContainer(
                for: schema,
                configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            )
            let context = ModelContext(container)
            let meal = BiteSchemaV1.MealEntity(id: mealID)
            meal.loggedAt = loggedAt
            meal.name = "Poha"
            context.insert(meal)
            let item = BiteSchemaV1.MealItemEntity(id: UUID())
            item.name = "Poha"
            item.calories = 250
            item.protein = 5
            context.insert(item)
            item.meal = meal
            try context.save()
        }

        let store = SwiftDataMealStore(
            container: try BiteStore.makeContainer(.onDisk(url)),
            photoStore: FakePhotoStore()
        )
        let migrated = try #require(try await store.meal(id: mealID))

        #expect(migrated.name == "Poha")
        #expect(migrated.loggedAt == loggedAt)
        #expect(migrated.items.count == 1)
        #expect(migrated.items.first?.nutrition == Nutrition(calories: 250, protein: 5))
        #expect(migrated.items.first?.barcode == nil)
        #expect(try await store.savedMeals().isEmpty)
    }
}

struct SchemaV2StoreTests {
    private let photos = FakePhotoStore()
    private let store: SwiftDataMealStore
    private let now = TestCalendar.date(2026, 10, 9, 13)

    init() throws {
        store = SwiftDataMealStore(container: try BiteStore.makeContainer(.inMemory), photoStore: photos)
    }

    @Test func itemWithoutNutritionStaysWithout() async throws {
        let meal = Meal.sample(
            loggedAt: now,
            items: [MealItem(name: "Mystery curry"), .sample(name: "Rice", calories: 200, position: 1)]
        )
        let saved = try await store.save(meal)
        let fetched = try #require(try await store.meal(id: saved.id))

        #expect(fetched.items.map(\.hasNutrition) == [false, true])
        #expect(fetched.nutritionCompleteness == .partial)
    }

    @Test func barcodeRoundTripsAsGTIN13() async throws {
        let barcode = try #require(Barcode("8901058851427"))
        var item = MealItem.sample(name: "Maggi", calories: 350)
        item.barcode = barcode
        let saved = try await store.save(.sample(loggedAt: now, items: [item]))

        let fetched = try #require(try await store.meal(id: saved.id))
        #expect(fetched.items.first?.barcode == barcode)
    }

    @Test func latestItemWithBarcodeComesFromNewestMeal() async throws {
        let barcode = try #require(Barcode("8901058851427"))
        var older = MealItem.sample(name: "Maggi", calories: 300)
        older.barcode = barcode
        var newer = MealItem.sample(name: "Maggi masala", calories: 350)
        newer.barcode = barcode
        _ = try await store.save(.sample(loggedAt: now.addingTimeInterval(-86_400), items: [older]))
        _ = try await store.save(.sample(loggedAt: now, items: [newer]))
        _ = try await store.save(.sample(loggedAt: now.addingTimeInterval(-3600), items: [.sample(name: "Tea")]))

        let found = try await store.latestItem(withBarcode: barcode)
        #expect(found?.name == "Maggi masala")
        #expect(try await store.latestItem(withBarcode: try #require(Barcode("5000112637922"))) == nil)
    }

    @Test func earliestLoggedAtIsOldestMeal() async throws {
        #expect(try await store.earliestLoggedAt() == nil)
        let oldest = now.addingTimeInterval(-10 * 86_400)
        _ = try await store.save(.sample(loggedAt: now))
        _ = try await store.save(.sample(loggedAt: oldest))
        #expect(try await store.earliestLoggedAt() == oldest)
    }

    @Test func removingAPhotoOnEditDeletesOnlyThatFile() async throws {
        var meal = Meal.sample(loggedAt: now)
        let kept = MealPhoto(mealID: meal.id, fileName: "kept.heic", role: .primary)
        let removed = MealPhoto(mealID: meal.id, fileName: "removed.heic", role: .additional)
        meal.photos = [kept, removed]
        meal = try await store.save(meal)

        meal.photos = [kept]
        _ = try await store.save(meal)

        #expect(await photos.deletedPhotos.map(\.id) == [removed.id])
        #expect(try await store.meal(id: meal.id)?.photos.map(\.id) == [kept.id])
    }

    @Test(.timeLimit(.minutes(1)))
    func mealUpdatesForOneMealEmitsChangesThenNilAfterDelete() async throws {
        let saved = try await store.save(.sample(loggedAt: now))
        var updates = store.mealUpdates(id: saved.id).makeAsyncIterator()
        let initial = await updates.next()
        #expect(initial == .some(saved))

        var edited = saved
        edited.notes = "Less salt"
        let resaved = try await store.save(edited)
        let afterEdit = await updates.next()
        #expect(afterEdit == .some(resaved))

        try await store.delete(mealID: saved.id)
        let afterDelete = await updates.next()
        #expect(afterDelete == .some(nil))
    }

    // MARK: Saved meals

    @Test func savedMealsAreCreatedUpdatedListedAndDeleted() async throws {
        let breakfast = SavedMeal(
            name: "Usual breakfast",
            items: [.sample(name: "Oats", calories: 300), .sample(name: "Banana", position: 1)])
        let chai = SavedMeal(name: "chai", category: .tea, items: [.sample(name: "Chai", calories: 90)])
        _ = try await store.save(breakfast)
        _ = try await store.save(chai)

        #expect(try await store.savedMeals().map(\.name) == ["chai", "Usual breakfast"])

        var renamed = breakfast
        renamed.name = "Weekday breakfast"
        renamed.items.removeLast()
        _ = try await store.save(renamed)
        let afterEdit = try await store.savedMeals()
        #expect(afterEdit.map(\.name) == ["chai", "Weekday breakfast"])
        #expect(afterEdit.last?.items.map(\.name) == ["Oats"])
        #expect(afterEdit.first?.category == .tea)

        try await store.delete(savedMealID: chai.id)
        try await store.delete(savedMealID: UUID())
        #expect(try await store.savedMeals().map(\.id) == [breakfast.id])
    }

    @Test(.timeLimit(.minutes(1)))
    func savedMealUpdatesEmitOnChange() async throws {
        var updates = store.savedMealUpdates().makeAsyncIterator()
        let initial = await updates.next()
        #expect(initial == [])

        let saved = try await store.save(SavedMeal(name: "Chai", items: [.sample(name: "Chai")]))
        let afterSave = await updates.next()
        #expect(afterSave?.map(\.id) == [saved.id])
    }
}

struct FileDraftStoreTests {
    private let temporary: TemporaryDirectory
    private let store: FileDraftStore
    private let savedAt = TestCalendar.date(2026, 10, 9, 13)

    init() throws {
        temporary = try TemporaryDirectory()
        let savedAt = savedAt
        store = FileDraftStore(folder: temporary.url.appending(path: "Drafts"), now: { savedAt })
    }

    private func sampleDraft() throws -> MealDraft {
        let item = MealItem.sample(name: "Biscuits", calories: 140)
        return MealDraft(
            meal: .sample(loggedAt: savedAt, items: [item]),
            newPhotos: [
                DraftPhoto(data: Data([1, 2, 3]), capturedAt: savedAt.addingTimeInterval(-600), role: .primary),
                DraftPhoto(data: Data([4, 5]), role: .additional),
            ],
            isTimeFromPhoto: true,
            facts: [item.id: NutritionFacts(per100: Nutrition(calories: 470), servingAmount: 30)]
        )
    }

    @Test func emptyStoreLoadsNil() async throws {
        #expect(try await store.loadDraft() == nil)
        try await store.clearDraft()
    }

    @Test func draftRoundTripsWithPhotosAndTime() async throws {
        let draft = try sampleDraft()
        try await store.saveDraft(draft)

        let loaded = try #require(try await store.loadDraft())
        #expect(loaded.draft == draft)
        #expect(loaded.savedAt == savedAt)
    }

    @Test func recognitionRoundTripsAndOlderDraftsLoadWithout() async throws {
        var draft = try sampleDraft()
        let itemID = try #require(draft.meal.items.first?.id)
        draft.recognition = DraftRecognition(
            regions: [itemID: .init(x: 0.1, y: 0.2, width: 0.3, height: 0.4)], suggestsAnotherAngle: true,
            cloudCheck: .checked([itemID]))
        try await store.saveDraft(draft)
        #expect(try await store.loadDraft()?.draft == draft)

        let file = temporary.url.appending(path: "Drafts/draft.json")
        var document = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        document["recognition"] = nil
        try JSONSerialization.data(withJSONObject: document).write(to: file)

        var older = draft
        older.recognition = nil
        #expect(try await store.loadDraft()?.draft == older)
    }

    @Test func savingReplacesPhotosThatAreGone() async throws {
        var draft = try sampleDraft()
        try await store.saveDraft(draft)
        draft.newPhotos.removeLast()
        try await store.saveDraft(draft)

        let files = try FileManager.default.contentsOfDirectory(
            at: temporary.url.appending(path: "Drafts"), includingPropertiesForKeys: nil)
        #expect(files.filter { $0.pathExtension == "photo" }.count == 1)
        #expect(try await store.loadDraft()?.draft == draft)
    }

    @Test func clearRemovesEverything() async throws {
        try await store.saveDraft(try sampleDraft())
        try await store.clearDraft()

        #expect(try await store.loadDraft() == nil)
        #expect(!FileManager.default.exists(temporary.url.appending(path: "Drafts")))
    }

    @Test func corruptDraftIsDiscarded() async throws {
        try await store.saveDraft(try sampleDraft())
        try Data("not json".utf8).write(to: temporary.url.appending(path: "Drafts/draft.json"))

        #expect(try await store.loadDraft() == nil)
        #expect(!FileManager.default.exists(temporary.url.appending(path: "Drafts")))
    }
}
