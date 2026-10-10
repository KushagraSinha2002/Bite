import BiteDomain
import BiteTestSupport
import Foundation
import Testing

struct MealDraftTests {
    private let now = TestCalendar.date(2026, 10, 9, 19)

    @Test func repeatingCopiesWithFreshIdentityTimeAndNoPhotos() {
        let original = Meal(
            loggedAt: now.addingTimeInterval(-86_400), name: "Dal chawal", tags: ["Lunch"], source: .camera,
            items: [.sample()],
            photos: [MealPhoto(mealID: UUID(), fileName: "a.heic", role: .primary)],
            revision: 3)

        let draft = MealDraft.repeating(original, now: now)

        #expect(draft.meal.id != original.id)
        #expect(draft.meal.loggedAt == now)
        #expect(draft.meal.source == .repeatMeal)
        #expect(draft.meal.photos.isEmpty)
        #expect(draft.newPhotos.isEmpty)
        #expect(draft.meal.revision == 0)
        #expect(draft.meal.tags == ["Lunch"])
        #expect(draft.meal.items.map(\.name) == ["Dal"])
        #expect(draft.meal.items.first?.id != original.items.first?.id)
    }

    @Test func repeatingScalesEveryItem() {
        let original = Meal(name: "Thali", items: [.sample(calories: 100), .sample(name: "Roti", calories: 80)])
        let draft = MealDraft.repeating(original, multiplier: 1.5, now: now)
        #expect(draft.meal.items.compactMap(\.nutrition?.calories) == [150, 120])
    }

    @Test func repeatingASavedMealUsesItsName() {
        let saved = SavedMeal(name: "Usual breakfast", items: [.sample(name: "Poha")])
        let draft = MealDraft.repeating(saved, multiplier: 2, now: now)
        #expect(draft.meal.name == "Usual breakfast")
        #expect(draft.meal.items.first?.portion.amount == 2)
    }

    @Test func photoTimeIsUsedWithinSevenDays() {
        let twoHoursAgo = now.addingTimeInterval(-7200)
        #expect(MealDraft.mealTime(forPhotoTakenAt: twoHoursAgo, now: now) == twoHoursAgo)
    }

    @Test func photoTimeIsIgnoredWhenOldFutureOrMissing() {
        #expect(MealDraft.mealTime(forPhotoTakenAt: now.addingTimeInterval(-8 * 86_400), now: now) == nil)
        #expect(MealDraft.mealTime(forPhotoTakenAt: now.addingTimeInterval(600), now: now) == nil)
        #expect(MealDraft.mealTime(forPhotoTakenAt: nil, now: now) == nil)
    }

    @Test func storedDraftIsRecoverableForADay() {
        let draft = MealDraft(meal: Meal())
        #expect(StoredDraft(draft: draft, savedAt: now.addingTimeInterval(-3600)).isRecoverable(now: now))
        #expect(!StoredDraft(draft: draft, savedAt: now.addingTimeInterval(-25 * 3600)).isRecoverable(now: now))
        #expect(!StoredDraft(draft: draft, savedAt: now.addingTimeInterval(3600)).isRecoverable(now: now))
    }

    @Test func savedMealFromUnknownMealUsesFallbackName() {
        let saved = SavedMeal(from: Meal(items: [.sample()]), fallbackName: "My meal", now: now)
        #expect(saved.name == "My meal")
        #expect(saved.totalNutrition.calories == 150)
    }
}

struct RecentMealsTests {
    private func meal(_ name: String?, hoursAgo: Double, items: [String] = ["Item"]) -> Meal {
        Meal(
            loggedAt: TestCalendar.date(2026, 10, 9, 20).addingTimeInterval(-hoursAgo * 3600),
            name: name,
            items: items.map { MealItem(name: $0) }
        )
    }

    @Test func newestFirstAndDeduplicatedIgnoringCaseSpacingAndOrder() {
        let meals = [
            meal("Dal chawal", hoursAgo: 30, items: ["Dal", "Rice"]),
            meal("dal  CHAWAL", hoursAgo: 5, items: ["rice", "dal"]),
            meal("Poha", hoursAgo: 10),
        ]
        let recent = RecentMeals.make(from: meals)
        #expect(recent.map(\.name) == ["dal  CHAWAL", "Poha"])
    }

    @Test func emptyUnknownMealsAreSkippedButUnknownWithItemsKept() {
        let meals = [meal(nil, hoursAgo: 1, items: []), meal(nil, hoursAgo: 2, items: ["Snack"])]
        #expect(RecentMeals.make(from: meals).count == 1)
    }

    @Test func limitIsApplied() {
        let meals = (0..<15).map { meal("Meal \($0)", hoursAgo: Double($0)) }
        #expect(RecentMeals.make(from: meals, limit: 10).count == 10)
    }
}

struct MealValidationTests {
    private let now = TestCalendar.date(2026, 10, 9, 19)

    @Test func emptyMealCannotBeSaved() {
        #expect(MealValidation.issues(for: Meal(loggedAt: now, name: "   "), now: now) == [.empty])
    }

    @Test(arguments: ["name", "item", "photo", "note"])
    func anyOneOfNameItemPhotoOrNoteIsEnough(kind: String) {
        var meal = Meal(loggedAt: now)
        var hasNewPhotos = false
        switch kind {
        case "name": meal.name = "Chai"
        case "item": meal.items = [MealItem(name: "Chai")]
        case "photo": hasNewPhotos = true
        default: meal.notes = "Something sweet"
        }
        #expect(MealValidation.issues(for: meal, hasNewPhotos: hasNewPhotos, now: now).isEmpty)
    }

    @Test func itemsNeedNamesAndValuesWithinLimits() {
        let unnamed = MealItem(name: "  ")
        let huge = MealItem(name: "Feast", nutrition: Nutrition(calories: 12_000, fat: 1_500))
        let issues = MealValidation.issues(for: Meal(loggedAt: now, items: [unnamed, huge]), now: now)
        #expect(
            issues == [
                .itemNameMissing(unnamed.id), .valueTooLarge(huge.id, .calories), .valueTooLarge(huge.id, .fat),
            ])
    }

    @Test func futureTimeIsRejectedBeyondTolerance() {
        #expect(MealValidation.issues(for: Meal(loggedAt: now.addingTimeInterval(30), name: "A"), now: now).isEmpty)
        #expect(
            MealValidation.issues(for: Meal(loggedAt: now.addingTimeInterval(3600), name: "A"), now: now)
                == [.timeInFuture])
    }

    @Test func normalizingTrimsNamesNotesTagsAndRenumbersItems() {
        let meal = Meal(
            name: "  Dal   chawal ",
            tags: ["Lunch", " lunch", ""],
            notes: "  extra ghee \n",
            items: [MealItem(position: 4, name: " Rice "), MealItem(position: 9, name: "Dal")]
        )
        let normalized = MealValidation.normalized(meal)
        #expect(normalized.name == "Dal chawal")
        #expect(normalized.tags == ["Lunch"])
        #expect(normalized.notes == "extra ghee")
        #expect(normalized.items.map(\.position) == [0, 1])
        #expect(normalized.items.first?.name == "Rice")
    }

    @Test func emptyNameTakesTheItemNames() {
        #expect(MealValidation.normalized(Meal(items: [MealItem(name: " Local  chikki ")])).name == "Local chikki")
        let twoItems = Meal(name: " ", items: [MealItem(name: "Rice"), MealItem(name: "Dal")])
        #expect(MealValidation.normalized(twoItems).name == "Rice and Dal")
        #expect(MealValidation.normalized(Meal(items: [MealItem(name: " ")])).isUnknown)
    }

    @Test func whitespaceOnlyNameBecomesUnknownAndLongNamesAreCapped() {
        #expect(MealValidation.normalized(Meal(name: " \n ")).isUnknown)
        let long = String(repeating: "a", count: 300)
        #expect(MealValidation.normalizedName(long)?.count == MealValidation.maximumNameLength)
    }
}
