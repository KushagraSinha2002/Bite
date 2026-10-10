import BiteDomain
import BiteTestSupport
import Foundation
import Testing

@testable import Bite

struct MealEditorModelTests {
    private let now = TestCalendar.date(2026, 10, 9, 13)

    private struct Stores {
        let meals = FakeMealStore()
        let photos = FakePhotoStore()
        let saved: FakeSavedMealStore
        let drafts = FakeDraftStore()

        init(savedMeals: [SavedMeal] = []) {
            saved = FakeSavedMealStore(savedMeals: savedMeals)
        }
    }

    private func model(_ draft: MealDraft, mode: MealEditorModel.Mode = .create, stores: Stores) -> MealEditorModel {
        MealEditorModel(
            mode: mode, draft: draft, mealStore: stores.meals, photoStore: stores.photos,
            savedMealStore: stores.saved, draftStore: stores.drafts, now: { [now] in now })
    }

    private func photoDraft() -> MealDraft {
        MealDraft(
            meal: Meal(loggedAt: now, name: "  Rajma   chawal ", source: .camera, items: [.sample(name: "Rajma")]),
            newPhotos: [DraftPhoto(data: Data([1, 2, 3]))])
    }

    // MARK: Saving

    @Test func savingWritesThePhotoThenTheNormalisedMeal() async throws {
        let stores = Stores()
        await stores.drafts.saveDraft(photoDraft())
        let model = model(photoDraft(), stores: stores)

        let saved = try #require(await model.save())
        #expect(saved.name == "Rajma chawal")
        #expect(saved.photos.count == 1)
        #expect(await stores.photos.storedData.count == 1)
        #expect(await stores.meals.allMeals.map(\.id) == [saved.id])
        #expect(await stores.drafts.stored == nil)
    }

    @Test func aFailedMealSaveDeletesThePhotosItWrote() async {
        let stores = Stores()
        await stores.meals.failSaves(with: FakeError())
        let model = model(photoDraft(), stores: stores)

        #expect(await model.save() == nil)
        #expect(model.saveFailure == .store)
        #expect(await stores.photos.storedData.isEmpty)
        #expect(await stores.photos.deletedPhotos.count == 1)
        #expect(model.draft.meal.name == "  Rajma   chawal ")
    }

    @Test func aPhotoFailureCanSaveWithoutThePhoto() async throws {
        let stores = Stores()
        await stores.photos.failSaves(with: FakeError())
        let model = model(photoDraft(), stores: stores)

        #expect(await model.save() == nil)
        #expect(model.saveFailure == .photo)
        #expect(await stores.meals.allMeals.isEmpty)

        let saved = try #require(await model.save(withoutNewPhotos: true))
        #expect(saved.photos.isEmpty)
        #expect(model.saveFailure == nil)
    }

    @Test func unnamedItemsAreFlaggedOnlyAfterTryingToSave() async {
        let stores = Stores()
        let model = model(MealDraft(meal: Meal(loggedAt: now, name: "Thali")), stores: stores)
        let itemID = model.addItem()
        #expect(!model.isNameMissing(itemID))

        #expect(await model.save() == nil)
        #expect(model.isNameMissing(itemID))
        #expect(model.saveFailure == nil)
        #expect(await stores.meals.allMeals.isEmpty)
    }

    @Test func anEmptyMealCannotBeSavedButAnUnknownPhotoCan() {
        let stores = Stores()
        #expect(model(MealDraft(meal: Meal(loggedAt: now)), stores: stores).isEmpty)
        let unknown = MealDraft(meal: Meal(loggedAt: now, source: .camera), newPhotos: [DraftPhoto(data: Data([1]))])
        #expect(!model(unknown, stores: stores).isEmpty)
    }

    // MARK: Favourites

    @Test func starringANewMealSavesAFavourite() async throws {
        let stores = Stores()
        let model = model(photoDraft(), stores: stores)
        model.isFavourite = true

        let saved = try #require(await model.save())
        let favourites = await stores.saved.savedMeals()
        #expect(favourites.map(\.name) == ["Rajma chawal"])
        #expect(favourites.first?.sourceMealID == saved.id)
    }

    @Test func unstarringAnEditedMealRemovesItsFavourite() async throws {
        let meal = Meal.sample(name: "Poha")
        let stores = Stores(savedMeals: [SavedMeal(from: meal, fallbackName: "Unknown", now: now)])
        let model = model(MealDraft(meal: meal), mode: .edit, stores: stores)
        await model.loadFavourite()
        #expect(model.isFavourite)
        #expect(!model.hasChanges)

        model.isFavourite = false
        #expect(model.hasChanges)
        _ = try #require(await model.save())
        #expect(await stores.saved.savedMeals().isEmpty)
    }

    // MARK: Items

    @Test func packagedPortionsRecomputeFromThePack() throws {
        let draft = MealDraft.previewPackaged
        let model = model(draft, stores: Stores())
        let biscuits = try #require(draft.meal.items.first)

        model.setPackagedPortion(.servings(2), for: biscuits.id)
        var item = try #require(model.draft.meal.items.first)
        #expect(item.nutrition?.calories == 170)
        #expect(item.portion == Portion(amount: 2, unit: .serving, label: "4 biscuits (18.8 g)"))
        #expect(item.provenance(of: .calories) == .database)

        model.setPackagedPortion(.amount(50), for: biscuits.id)
        item = try #require(model.draft.meal.items.first)
        #expect(item.nutrition?.calories == 227)
        #expect(item.portion == Portion(amount: 50, unit: .gram))
    }

    @Test func settingThePortionOfAPackUsesThePack() throws {
        let draft = MealDraft.previewPackaged
        let model = model(draft, stores: Stores())
        let biscuits = try #require(draft.meal.items.first)

        model.setPortionAmount(2, for: biscuits.id)
        let item = try #require(model.draft.meal.items.first)
        #expect(item.nutrition?.calories == 170)
        #expect(item.portion.amount == 2)
    }

    @Test func settingThePortionWithoutAPackScalesTheValues() throws {
        var crax = MealItem(
            name: "Crax", portion: Portion(amount: 0.5, label: "0.25 × 1.5 × 2 × 20 g"),
            nutrition: Nutrition(calories: 75, protein: 1, carbohydrates: 9.7, fat: 3.6), provenance: .label)
        crax.estimatedNutrition = crax.nutrition
        let model = model(MealDraft(meal: .sample(items: [crax])), stores: Stores())

        model.setPortionAmount(1, for: crax.id)
        let item = try #require(model.draft.meal.items.first)
        #expect(item.portion == Portion(amount: 1, unit: .serving, label: "20 g"))
        #expect(item.nutrition?.calories == 150)
        #expect(item.provenance(of: .calories) == .label)
    }

    @Test func settingTheFirstAmountLeavesTheValues() throws {
        let chai = MealItem(name: "Chai", nutrition: Nutrition(calories: 90))
        let model = model(MealDraft(meal: .sample(items: [chai])), stores: Stores())

        model.setPortionAmount(2, for: chai.id)
        let item = try #require(model.draft.meal.items.first)
        #expect(item.portion.amount == 2)
        #expect(item.nutrition?.calories == 90)
    }

    @Test func lowConfidenceAsksBeforeSavingUntilThePortionIsSet() throws {
        let rice = MealItem(
            name: "Rice", portion: .servings(1, each: "1 bowl"), nutrition: Nutrition(calories: 200),
            estimatedNutrition: Nutrition(calories: 200), identityConfidence: Confidence(0.9),
            portionConfidence: Confidence(0.3), provenance: .estimate)
        let model = model(MealDraft(meal: Meal(loggedAt: now, source: .camera, items: [rice])), stores: Stores())
        #expect(model.needsLowConfidenceConfirmation)

        model.setPortionAmount(1.5, for: rice.id)

        #expect(model.draft.meal.items[0].portionConfidence == nil)
        #expect(!model.needsLowConfidenceConfirmation)
        #expect(!self.model(model.draft, mode: .edit, stores: Stores()).needsLowConfidenceConfirmation)
    }

    @Test func editedValuesBecomeTheUsers() throws {
        let model = model(MealDraft.previewPackaged, stores: Stores())
        model.draft.meal.items[0].setValue(100, for: .calories)
        let item = try #require(model.draft.meal.items.first)
        #expect(item.valueProvenances == [.database, .user])
    }

    @Test func clearingEveryValueMeansNoValuesYet() {
        var item = MealItem(name: "Chai")
        item.setValue(90, for: .calories)
        #expect(item.nutrition?.calories == 90)
        item.setValue(nil, for: .calories)
        #expect(item.nutrition == nil)
    }

    @Test func itemsMoveAndDeleteWithTheirFacts() throws {
        let draft = MealDraft.previewPackaged
        let model = model(draft, stores: Stores())
        let biscuits = try #require(draft.meal.items.first)

        model.moveItem(biscuits.id, by: 1)
        #expect(model.draft.meal.items.last?.id == biscuits.id)
        model.moveItem(biscuits.id, by: 1)
        #expect(model.draft.meal.items.last?.id == biscuits.id)

        model.deleteItem(biscuits.id)
        #expect(model.draft.meal.items.map(\.name) == ["Chai"])
        #expect(model.draft.facts.isEmpty)
    }

    // MARK: Recovery and discarding

    @Test func newMealsAreKeptForRecoveryAndDiscardingClearsThem() async {
        let stores = Stores()
        let model = model(photoDraft(), stores: stores)
        await model.storeForRecovery()
        #expect(await stores.drafts.stored?.draft == model.draft)

        await model.discard()
        #expect(await stores.drafts.stored == nil)
        #expect(await stores.photos.storedData.isEmpty)
    }

    @Test func editsAreNotKeptForRecovery() async {
        let stores = Stores()
        let model = model(MealDraft(meal: Meal.sample()), mode: .edit, stores: stores)
        await model.storeForRecovery()
        #expect(await stores.drafts.stored == nil)
    }
}
