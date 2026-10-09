import BiteDomain
import BiteTestSupport
import Testing

struct NutritionFactsTests {
    private let biscuits = NutritionFacts(
        per100: Nutrition(calories: 450, protein: 7, carbohydrates: 75, fat: 14),
        perServing: Nutrition(calories: 90, protein: 1.4, carbohydrates: 15, fat: 2.8),
        servingAmount: 20,
        servingLabel: "4 biscuits (20 g)"
    )

    @Test func servingsUsePerServingValues() {
        let expected = Nutrition(calories: 180, protein: 2.8, carbohydrates: 30, fat: 5.6)
        #expect(expected.isApproximatelyEqual(to: biscuits.nutrition(servings: 2)))
    }

    @Test func servingsFallBackToPer100TimesServingSize() {
        let per100Only = NutritionFacts(per100: Nutrition(calories: 400, protein: 10), servingAmount: 30)
        #expect(Nutrition(calories: 120, protein: 3).isApproximatelyEqual(to: per100Only.nutrition(servings: 1)))
    }

    @Test func servingsWithoutServingSizeAreUnknown() {
        let per100Only = NutritionFacts(per100: Nutrition(calories: 400))
        #expect(per100Only.nutrition(servings: 1) == nil)
    }

    @Test func amountUsesPer100Values() {
        #expect(biscuits.nutrition(amount: 50)?.calories == 225)
    }

    @Test func amountFallsBackToPerServingRatio() {
        let perServingOnly = NutritionFacts(perServing: Nutrition(calories: 90), servingAmount: 20)
        #expect(perServingOnly.nutrition(amount: 40)?.calories == 180)
    }

    @Test func defaultPortionIsOneServingWhenKnown() {
        let (portion, nutrition) = biscuits.defaultPortion()
        #expect(portion == Portion(amount: 1, unit: .serving, label: "4 biscuits (20 g)"))
        #expect(nutrition?.calories == 90)
    }

    @Test func defaultPortionIs100WhenServingUnknown() {
        let juice = NutritionFacts(per100Unit: .milliliter, per100: Nutrition(calories: 46))
        let (portion, nutrition) = juice.defaultPortion()
        #expect(portion == Portion(amount: 100, unit: .milliliter))
        #expect(nutrition?.calories == 46)
    }

    @Test func nonPositiveServingSizeIsIgnored() {
        #expect(NutritionFacts(servingAmount: 0).servingAmount == nil)
    }

    @Test func kilojoulesConvertToKilocalories() {
        #expect(abs(Nutrition.kilocalories(fromKilojoules: 1883) - 450.05) < 0.01)
    }
}

struct NutritionCheckTests {
    @Test func matchingMacrosArePlausible() {
        let biscuits = Nutrition(calories: 450, protein: 7, carbohydrates: 75, fat: 14)
        #expect(NutritionCheck.check(biscuits) == .plausible)
    }

    @Test func caloriesFarFromMacrosDoNotAddUp() {
        let typo = Nutrition(calories: 45, protein: 7, carbohydrates: 75, fat: 14)
        guard case .doesNotAddUp(let expected) = NutritionCheck.check(typo) else {
            Issue.record("Expected a warning")
            return
        }
        #expect(abs(expected - 454) < 0.001)
    }

    @Test func smallDifferencesInSmallPortionsPass() {
        let tea = Nutrition(calories: 30, protein: 0, carbohydrates: 0, fat: 0)
        #expect(NutritionCheck.check(tea) == .plausible)
    }

    @Test func zeroIsPlausible() {
        #expect(NutritionCheck.check(.zero) == .plausible)
    }
}

struct NutritionFieldTests {
    @Test func subscriptReadsAndWritesEachField() {
        var nutrition = Nutrition.zero
        for (index, field) in Nutrition.Field.allCases.enumerated() {
            nutrition[field] = Double(index + 1)
        }
        #expect(nutrition == Nutrition(calories: 1, protein: 2, carbohydrates: 3, fat: 4))
        nutrition[.fat] = -5
        #expect(nutrition.fat == 0)
    }

    @Test func scalingMultipliesEveryValue() {
        let nutrition = Nutrition(calories: 100, protein: 2, carbohydrates: 10, fat: 4)
        #expect(
            nutrition.scaled(by: 1.5).isApproximatelyEqual(
                to: Nutrition(calories: 150, protein: 3, carbohydrates: 15, fat: 6)))
        #expect(nutrition.scaled(by: -1) == .zero)
        #expect(nutrition.scaled(by: .nan) == .zero)
    }

    @Test func completenessCombinesParts() {
        #expect(NutritionCompleteness.combining([.complete, .complete]) == .complete)
        #expect(NutritionCompleteness.combining([.complete, .none]) == .partial)
        #expect(NutritionCompleteness.combining([.none, .none]) == .none)
        #expect(NutritionCompleteness.combining([.partial]) == .partial)
        #expect(NutritionCompleteness.combining([]) == .none)
    }
}
