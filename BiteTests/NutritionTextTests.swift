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

    @Test func describesPortionsInTheirOwnWordsFirst() {
        #expect(
            NutritionFormat.portion(Portion(amount: 1, unit: .serving, label: " one katori "), locale: locale)
                == "one katori")
        #expect(NutritionFormat.portion(Portion(amount: 150, unit: .gram), locale: locale) == "150 g")
        #expect(NutritionFormat.portion(Portion(amount: 200, unit: .milliliter), locale: locale) == "200 mL")
        #expect(NutritionFormat.portion(Portion(amount: 1.5, unit: .serving), locale: locale) == "1.5 servings")
        #expect(NutritionFormat.portion(Portion(), locale: locale) == nil)
    }

    @Test func packLabelsGetASpaceBeforeTheUnit() {
        #expect(NutritionFormat.portionLabel("20g") == "20 g")
        #expect(NutritionFormat.portionLabel("2 × 18.8G") == "2 × 18.8 G")
        #expect(NutritionFormat.portionLabel("200ml bottle") == "200 ml bottle")
        #expect(NutritionFormat.portionLabel("1 piece (70 g)") == "1 piece (70 g)")
        #expect(NutritionFormat.portionLabel("5gms") == "5gms")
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
