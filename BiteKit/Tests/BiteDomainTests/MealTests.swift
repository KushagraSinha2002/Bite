import BiteDomain
import Foundation
import Testing

struct MealTests {
    @Test func mealWithoutNameIsUnknown() {
        #expect(Meal().isUnknown)
        #expect(!Meal(name: "Dal chawal").isUnknown)
    }

    @Test func totalNutritionSumsItems() {
        let meal = Meal(items: [
            MealItem(name: "Rice", nutrition: Nutrition(calories: 200, protein: 4, carbohydrates: 45, fat: 1)),
            MealItem(name: "Dal", nutrition: Nutrition(calories: 150, protein: 9, carbohydrates: 20, fat: 4)),
        ])
        #expect(meal.totalNutrition == Nutrition(calories: 350, protein: 13, carbohydrates: 65, fat: 5))
    }

    @Test func primaryPhotoPrefersPrimaryRole() {
        let mealID = UUID()
        let extra = MealPhoto(mealID: mealID, fileName: "a.heic", role: .additional)
        let primary = MealPhoto(mealID: mealID, fileName: "b.heic", role: .primary)
        #expect(Meal(id: mealID, photos: [extra, primary]).primaryPhoto == primary)
        #expect(Meal(id: mealID, photos: [extra]).primaryPhoto == extra)
        #expect(Meal().primaryPhoto == nil)
    }

    @Test func itemIsCorrectedOnlyWhenEditedAwayFromEstimate() {
        let estimate = Nutrition(calories: 300)
        var item = MealItem(name: "Paneer", nutrition: estimate, estimatedNutrition: estimate, provenance: .estimate)
        #expect(!item.isCorrected)

        item.nutrition = Nutrition(calories: 250)
        #expect(item.isCorrected)

        #expect(!MealItem(name: "Manual", nutrition: Nutrition(calories: 100)).isCorrected)
    }

    @Test func beverageCategories() {
        #expect(!MealCategory.food.isBeverage)
        #expect(MealCategory.allCases.filter(\.isBeverage).count == MealCategory.allCases.count - 1)
    }

    @Test func storedRawValuesAreStable() {
        #expect(MealSource.repeatMeal.rawValue == "repeat")
        #expect(MealCategory.otherDrink.rawValue == "otherDrink")
        #expect(Provenance.estimate.rawValue == "estimate")
        #expect(PhotoRole.additional.rawValue == "additional")
        #expect(Portion.Unit.milliliter.rawValue == "milliliter")
        #expect(LearnedPreference.Kind.drinkOrder.rawValue == "drinkOrder")
    }

    @Test func portionAmountIsNeverNegative() {
        #expect(Portion(amount: -5, unit: .gram).amount == 0)
        #expect(Portion(unit: .serving, label: "about one bowl").amount == nil)
    }
}
