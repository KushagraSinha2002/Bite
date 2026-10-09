import BiteDomain
import BiteTestSupport
import Foundation
import Testing

struct MealItemTests {
    private let label = Nutrition(calories: 90, protein: 1.4, carbohydrates: 15, fat: 2.8)

    @Test func itemWithoutValuesHasNoProvenance() {
        let item = MealItem(name: "Sambar")
        #expect(!item.hasNutrition)
        #expect(item.provenance(of: .calories) == nil)
    }

    @Test func unchangedSourceValuesKeepTheirSource() {
        let item = MealItem(name: "Biscuits", nutrition: label, estimatedNutrition: label, provenance: .label)
        for field in Nutrition.Field.allCases {
            #expect(item.provenance(of: field) == .label)
        }
    }

    @Test func editedValueBecomesUserWhileOthersKeepSource() {
        var item = MealItem(name: "Biscuits", nutrition: label, estimatedNutrition: label, provenance: .database)
        item.nutrition?.calories = 100
        #expect(item.provenance(of: .calories) == .user)
        #expect(item.provenance(of: .protein) == .database)
        #expect(item.isCorrected)
    }

    @Test func manualItemsAreUser() {
        let item = MealItem(name: "Chai", nutrition: Nutrition(calories: 90))
        #expect(item.provenance(of: .fat) == .user)
    }

    @Test func scalingKeepsProvenance() {
        let item = MealItem(name: "Biscuits", nutrition: label, estimatedNutrition: label, provenance: .label)
        let doubled = item.scaled(by: 2)
        #expect(doubled.nutrition?.calories == 180)
        #expect(doubled.provenance(of: .calories) == .label)
        #expect(!doubled.isCorrected)
    }

    @Test func scalingADescriptionOnlyPortionCountsServings() {
        let portion = Portion(label: "one katori")
        #expect(portion.scaled(by: 1.5) == Portion(amount: 1.5, unit: .serving, label: "one katori"))
        #expect(portion.scaled(by: 1) == portion)
        #expect(Portion(amount: 200, unit: .gram).scaled(by: 0.5) == Portion(amount: 100, unit: .gram))
    }

    @Test func scalingKeepsWhatOneServingIs() {
        let portion = Portion.servings(1, each: "20 g")
        let scaled = portion.scaled(by: 2).scaled(by: 1.5).scaled(by: 1.5)
        #expect(scaled == Portion(amount: 4.5, unit: .serving, label: "20 g"))
        #expect(Portion.servings(2, each: "20 g") == Portion(amount: 2, unit: .serving, label: "20 g"))
    }

    @Test func baseLabelDropsMultipliersFromEarlierBuilds() {
        #expect(Portion(amount: 1, label: "0.25 × 1.5 × 2 × 20 g").baseLabel == "20 g")
        #expect(Portion(amount: 2, label: "2 × 4 biscuits (18.8 g)").baseLabel == "4 biscuits (18.8 g)")
        #expect(Portion(amount: 1, label: " 1 katori ").baseLabel == "1 katori")
        #expect(Portion(amount: 1, label: "1 × 2").baseLabel == "2")
    }

    @Test func itemsRoundTripThroughCodable() throws {
        let item = MealItem(
            name: "Biscuits", nutrition: label, estimatedNutrition: label, provenance: .label,
            barcode: Barcode("8901719101038"))
        let decoded = try JSONDecoder().decode(MealItem.self, from: JSONEncoder().encode(item))
        #expect(decoded == item)
    }
}

struct MealCompletenessTests {
    @Test func totalsSkipItemsWithoutValues() {
        let meal = Meal(items: [.sample(calories: 200), MealItem(name: "Sambar")])
        #expect(meal.totalNutrition.calories == 200)
        #expect(meal.nutritionCompleteness == .partial)
    }

    @Test func mealWithoutValuesIsNone() {
        #expect(Meal(items: [MealItem(name: "Dosa")]).nutritionCompleteness == .none)
        #expect(Meal().nutritionCompleteness == .none)
        #expect(Meal().totalNutrition == .zero)
    }

    @Test func mealWithAllValuesIsComplete() {
        #expect(Meal(items: [.sample(), .sample(name: "Rice")]).nutritionCompleteness == .complete)
    }

    @Test func healthSyncIsOffByDefault() {
        #expect(!Meal().healthSyncEnabled)
    }
}
