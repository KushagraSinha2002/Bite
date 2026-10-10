import BiteDomain
import Foundation
import OSLog
import Observation

/// The confirmation sheet's state (PRD CON-1 to CON-7), for a new meal or an edit.
///
/// Nothing reaches disk until ``save(withoutNewPhotos:)``: photos are written first, then
/// the meal, and the photos are deleted again if the meal can't be saved (CON-5).
@Observable
final class MealEditorModel {
    enum Mode: Equatable {
        /// Confirming a draft from capture, a repeat or recovery.
        case create
        /// Changing a saved meal.
        case edit
    }

    /// Why the last save failed.
    enum SaveFailure: Equatable {
        /// A photo couldn't be written, usually for lack of storage.
        case photo
        /// The meal couldn't be saved.
        case store
    }

    let mode: Mode
    /// The meal being confirmed, with photos not yet written.
    var draft: MealDraft
    /// Whether the meal will be (or stays) a favourite.
    var isFavourite = false
    private(set) var isSaving = false
    var saveFailure: SaveFailure?
    /// Set by the first save attempt with problems, so empty fields aren't flagged while typing.
    private(set) var showsValidation = false

    @ObservationIgnored private let initialDraft: MealDraft
    @ObservationIgnored private var initialFavourite = false
    @ObservationIgnored private var favouriteID: SavedMeal.ID?
    @ObservationIgnored private let mealStore: any MealStoring
    @ObservationIgnored private let photoStore: any PhotoStoring
    @ObservationIgnored private let savedMealStore: any SavedMealStoring
    @ObservationIgnored private let draftStore: any DraftStoring
    @ObservationIgnored private let now: () -> Date

    init(
        mode: Mode,
        draft: MealDraft,
        mealStore: any MealStoring,
        photoStore: any PhotoStoring,
        savedMealStore: any SavedMealStoring,
        draftStore: any DraftStoring,
        now: @escaping () -> Date = { .now }
    ) {
        self.mode = mode
        self.draft = draft
        initialDraft = draft
        self.mealStore = mealStore
        self.photoStore = photoStore
        self.savedMealStore = savedMealStore
        self.draftStore = draftStore
        self.now = now
    }

    // MARK: State

    /// Whether discarding would lose anything the user did.
    var hasChanges: Bool {
        draft != initialDraft || isFavourite != initialFavourite
    }

    /// Everything stopping the save right now.
    var issues: [MealValidation.Issue] {
        MealValidation.issues(for: draft.meal, hasNewPhotos: !draft.newPhotos.isEmpty, now: now())
    }

    /// Whether the meal has nothing in it at all, so Save stays disabled.
    var isEmpty: Bool {
        issues.contains(.empty)
    }

    /// Whether to flag `item` for having no name.
    func isNameMissing(_ itemID: MealItem.ID) -> Bool {
        showsValidation && issues.contains(.itemNameMissing(itemID))
    }

    /// The latest time the meal may have.
    var latestMealTime: Date {
        now()
    }

    /// Whether saving asks the user to confirm first, because Bite is unsure about the
    /// meal as it is now (PRD CON-2).
    var needsLowConfidenceConfirmation: Bool {
        mode == .create && Meal.overallConfidence(of: draft.meal.items)?.level == .low
    }

    // MARK: Items

    /// Adds an empty item at the end and returns its ID.
    @discardableResult
    func addItem() -> MealItem.ID {
        let item = MealItem(position: draft.meal.items.count, name: "")
        draft.meal.items.append(item)
        return item.id
    }

    /// Removes an item and any pack facts kept for it.
    func deleteItem(_ itemID: MealItem.ID) {
        draft.meal.items.removeAll { $0.id == itemID }
        draft.facts[itemID] = nil
    }

    /// Moves an item one place up (`offset` -1) or down (+1).
    func moveItem(_ itemID: MealItem.ID, by offset: Int) {
        guard let index = draft.meal.items.firstIndex(where: { $0.id == itemID }) else { return }
        let target = index + offset
        guard draft.meal.items.indices.contains(target) else { return }
        draft.meal.items.swapAt(index, target)
    }

    /// Scales an item's portion and values, such as "half of that".
    func scaleItem(_ itemID: MealItem.ID, by factor: Double) {
        guard let index = draft.meal.items.firstIndex(where: { $0.id == itemID }) else { return }
        draft.meal.items[index] = draft.meal.items[index].scaled(by: factor)
        draft.meal.items[index].portionConfidence = nil
    }

    /// Sets how much of an item was eaten, in its current unit, and keeps its values in step.
    /// The user set the portion, so Bite's confidence in it no longer applies.
    ///
    /// A pack's values are recomputed from its facts. Otherwise the values scale with the
    /// amount, as they do for "twice as much"; an item that had no amount just gets one.
    func setPortionAmount(_ amount: Double, for itemID: MealItem.ID) {
        guard amount > 0, let index = draft.meal.items.firstIndex(where: { $0.id == itemID }) else { return }
        let item = draft.meal.items[index]
        if draft.facts[itemID] != nil {
            setPackagedPortion(item.portion.unit == .serving ? .servings(amount) : .amount(amount), for: itemID)
            return
        }
        var updated = item
        if let current = item.portion.amount, current > 0 {
            updated = item.scaled(by: amount / current)
        }
        updated.portion.amount = amount
        updated.portion.label = item.portion.baseLabel
        updated.portionConfidence = nil
        draft.meal.items[index] = updated
    }

    /// Sets a packaged item to `portion`, recomputing its values from the pack facts.
    ///
    /// Values come fresh from the pack, so a manual edit to the numbers is replaced.
    func setPackagedPortion(_ portion: PackagedPortion, for itemID: MealItem.ID) {
        guard let facts = draft.facts[itemID],
            let index = draft.meal.items.firstIndex(where: { $0.id == itemID })
        else { return }
        let nutrition: Nutrition?
        var item = draft.meal.items[index]
        switch portion {
        case .servings(let servings):
            nutrition = facts.nutrition(servings: servings)
            item.portion = .servings(servings, each: facts.servingLabel)
        case .amount(let amount):
            nutrition = facts.nutrition(amount: amount)
            item.portion = Portion(amount: amount, unit: facts.per100Unit)
        }
        guard let nutrition else { return }
        item.nutrition = nutrition
        item.estimatedNutrition = nutrition
        item.portionConfidence = nil
        draft.meal.items[index] = item
    }

    // MARK: Recognition

    /// Uses another angle's analysis (PRD REC-5).
    func applyAngle(_ angle: MealDraft, use: DraftRecognition.AngleUse) {
        draft = draft.addingAngle(angle, use: use)
    }

    // MARK: Photos

    /// Removes a saved photo; its file is deleted when the edit is saved.
    func removePhoto(_ photoID: MealPhoto.ID) {
        draft.meal.photos.removeAll { $0.id == photoID }
    }

    // MARK: Favourites

    /// Looks up whether the meal being edited is already a favourite.
    func loadFavourite() async {
        guard mode == .edit else { return }
        let mealID = draft.meal.id
        guard let saved = try? await savedMealStore.savedMeals().first(where: { $0.sourceMealID == mealID }) else {
            return
        }
        favouriteID = saved.id
        initialFavourite = true
        isFavourite = true
    }

    // MARK: Saving

    /// Validates and saves. Returns the saved meal, or `nil` when there were problems
    /// (``showsValidation`` is set) or the save failed (``saveFailure`` is set).
    ///
    /// - Parameter withoutNewPhotos: Drops photos not yet written, after a photo failure.
    func save(withoutNewPhotos: Bool = false) async -> Meal? {
        guard !isSaving else { return nil }
        if withoutNewPhotos {
            draft.newPhotos = []
        }
        guard issues.isEmpty else {
            showsValidation = true
            return nil
        }
        isSaving = true
        saveFailure = nil
        defer { isSaving = false }

        var meal = MealValidation.normalized(draft.meal)
        meal.overallConfidence = Meal.overallConfidence(of: meal.items) ?? meal.overallConfidence
        meal.updatedAt = now()
        var written: [MealPhoto] = []
        for photo in draft.newPhotos {
            do {
                written.append(try await photoStore.save(photo.data, mealID: meal.id, role: photo.role))
            } catch {
                Log.capture.error("Saving a meal photo failed: \(error)")
                await deletePhotos(written)
                saveFailure = .photo
                return nil
            }
        }
        meal.photos += written

        let saved: Meal
        do {
            saved = try await mealStore.save(meal)
        } catch {
            Log.capture.error("Saving a meal failed: \(error)")
            await deletePhotos(written)
            saveFailure = .store
            return nil
        }

        await updateFavourite(for: saved)
        if mode == .create {
            try? await draftStore.clearDraft()
        }
        return saved
    }

    /// Leaves without saving. Nothing stays on disk, including the recovery draft.
    func discard() async {
        guard mode == .create else { return }
        try? await draftStore.clearDraft()
    }

    /// Keeps a new meal for recovery, for when iOS ends the app before it's saved.
    func storeForRecovery() async {
        guard mode == .create, !isEmpty else { return }
        do {
            try await draftStore.saveDraft(draft)
        } catch {
            Log.capture.error("Storing the recovery draft failed: \(error)")
        }
    }

    private func updateFavourite(for meal: Meal) async {
        do {
            if isFavourite, favouriteID == nil {
                let fallback = String(localized: .mealUnknownName)
                let saved = try await savedMealStore.save(SavedMeal(from: meal, fallbackName: fallback, now: now()))
                favouriteID = saved.id
            } else if !isFavourite, let favouriteID {
                try await savedMealStore.delete(savedMealID: favouriteID)
                self.favouriteID = nil
            }
        } catch {
            Log.capture.error("Updating the favourite failed: \(error)")
        }
    }

    private func deletePhotos(_ photos: [MealPhoto]) async {
        for photo in photos {
            try? await photoStore.deletePhoto(photo)
        }
    }
}

/// How much of a packaged food was eaten: servings, or grams or millilitres.
enum PackagedPortion: Equatable {
    case servings(Double)
    case amount(Double)
}

extension MealItem {
    /// Sets one value from a number field. Clearing every value of an item that never had
    /// source values returns it to "no values yet".
    mutating func setValue(_ value: Double?, for field: Nutrition.Field) {
        var values = nutrition ?? .zero
        values[field] = value ?? 0
        nutrition = values == .zero && estimatedNutrition == nil ? nil : values
    }

    /// The distinct sources of the item's values, the original source first.
    var valueProvenances: [Provenance] {
        var seen: [Provenance] = []
        for field in Nutrition.Field.allCases {
            if let provenance = provenance(of: field), !seen.contains(provenance) {
                seen.append(provenance)
            }
        }
        if let index = seen.firstIndex(of: provenance), index > 0 {
            seen.insert(seen.remove(at: index), at: 0)
        }
        return seen
    }
}
