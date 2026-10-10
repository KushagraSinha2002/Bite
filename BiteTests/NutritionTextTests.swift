import BiteDomain
import Foundation
import Testing

@testable import Bite

struct NutritionTextTests {
    private let locale = Locale(identifier: "en_US")

    @Test func formatsCaloriesAsWholeKilocalories() {
        #expect(NutritionFormat.calories(452.4, locale: locale) == "452 kcal")
        #expect(NutritionFormat.caloriesSpoken(452.4, locale: locale) == "452 kilocalories")
    }

    @Test func formatsGramsWithAtMostOneDecimal() {
        #expect(NutritionFormat.grams(12, locale: locale) == "12 g")
        #expect(NutritionFormat.grams(12.46, locale: locale) == "12.5 g")
    }

    @Test func usesTheLocaleDecimalSeparator() {
        #expect(NutritionFormat.grams(12.5, locale: Locale(identifier: "de_DE")) == "12,5 g")
    }

    @Test func describesPortions() {
        #expect(
            NutritionFormat.portion(Portion(amount: 1, unit: .serving, label: " 1 katori "), locale: locale)
                == "1 serving (1 katori)")
        #expect(
            NutritionFormat.portion(Portion(amount: 2.25, unit: .serving, label: "20g"), locale: locale)
                == "2.25 servings (20 g each)")
        #expect(
            NutritionFormat.portion(Portion(amount: 1, unit: .serving, label: "0.25 × 1.5 × 2 × 20 g"), locale: locale)
                == "1 serving (20 g)")
        #expect(
            NutritionFormat.portion(Portion(amount: 1, unit: .serving, label: "1 portion (70 g)"), locale: locale)
                == "1 serving (70 g)")
        #expect(
            NutritionFormat.portion(Portion(amount: 1, unit: .serving, label: "1 tsp (20 g)"), locale: locale)
                == "1 serving (1 tsp, 20 g)")
        #expect(
            NutritionFormat.portion(Portion(amount: 2, unit: .serving, label: "1 piece (70g)"), locale: locale)
                == "2 servings (1 piece, 70 g each)")
        #expect(NutritionFormat.portion(Portion(label: "about a bowl"), locale: locale) == "about a bowl")
        #expect(NutritionFormat.portion(Portion(amount: 150, unit: .gram), locale: locale) == "150 g")
        #expect(NutritionFormat.portion(Portion(amount: 200, unit: .milliliter), locale: locale) == "200 mL")
        #expect(NutritionFormat.portion(Portion(amount: 1.5, unit: .serving), locale: locale) == "1.5 servings")
        #expect(NutritionFormat.portion(Portion(), locale: locale) == nil)
    }

    @Test func packLabelsGetASpaceBeforeTheUnit() {
        #expect(NutritionFormat.portionLabel("20g") == "20 g")
        #expect(NutritionFormat.portionLabel("2 × 18.8G") == "2 × 18.8 g")
        #expect(NutritionFormat.portionLabel("200ml bottle") == "200 mL bottle")
        #expect(NutritionFormat.portionLabel("200 ML") == "200 mL")
        #expect(NutritionFormat.portionLabel("1.5 l") == "1.5 L")
        #expect(NutritionFormat.portionLabel("1 piece (70 g)") == "1 piece (70 g)")
        #expect(NutritionFormat.portionLabel("5gms") == "5gms")
    }

    @Test func genericServingLabelsReduceToTheirSize() {
        #expect(NutritionFormat.portionLabel("1 portion (70 g)") == "70 g")
        #expect(NutritionFormat.portionLabel("1 Portion (330 ml)") == "330 mL")
        #expect(NutritionFormat.portionLabel("Per serve (18.8 g)") == "18.8 g")
        #expect(NutritionFormat.portionLabel("1 serving (40g)") == "40 g")
        #expect(NutritionFormat.portionLabel("1 tsp (20 g)") == "1 tsp (20 g)")
    }

    @Test func portionWheelOffersStepsAndKeepsAnOddAmount() {
        let servings = PortionChoices.amounts(for: .serving, including: 1)
        #expect(servings.first == 0.25)
        #expect(servings.last == 20)
        #expect(servings.count == 80)
        let grams = PortionChoices.amounts(for: .gram, including: 18.8)
        #expect(Array(grams.prefix(5)) == [5, 10, 15, 18.8, 20])
        #expect(grams.last == 2_000)
        #expect(PortionChoices.amounts(for: .serving, including: nil).count == 80)
    }

    @Test func hiddenCaloriesShowNothing() {
        for completeness in [NutritionCompleteness.complete, .partial, .none] {
            let content = CaloriesText.Content(calories: 450, completeness: completeness, hideCalories: true)
            #expect(content == .hidden)
            #expect(content.text(locale: locale) == nil)
            #expect(content.spokenText(locale: locale) == nil)
        }
    }

    @Test func noValuesNeverReadsZero() {
        let content = CaloriesText.Content(calories: 0, completeness: .none, hideCalories: false)
        #expect(content.text(locale: locale) == "No values yet")
    }

    @Test func partialValuesAreALowerBound() {
        let content = CaloriesText.Content(calories: 250, completeness: .partial, hideCalories: false)
        #expect(content.text(locale: locale) == "At least 250 kcal")
        #expect(content.spokenText(locale: locale) == "At least 250 kilocalories")
    }

    @Test func completeValuesShowTheTotal() {
        let content = CaloriesText.Content(calories: 452, completeness: .complete, hideCalories: false)
        #expect(content.text(locale: locale) == "452 kcal")
    }
}
