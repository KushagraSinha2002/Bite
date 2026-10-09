import BiteDomain
import Foundation
import Testing

@testable import BiteServices

struct NutritionLabelParserTests {
    @Test func perHundredAndPerServingColumnsWithRDA() throws {
        let facts = try #require(
            NutritionLabelParser.parse([
                "Nutrients Per 100 g Per serve (25 g) %RDA*",
                "Energy (kcal) 480 120 6",
                "Protein (g) 8 2",
                "Carbohydrate (g) 64 16",
                "of which Total Sugars (g) 20 5",
                "Total Fat (g) 21 5.3 7.8",
                "Saturated Fat (g) 10 2.5 11",
            ]))

        #expect(facts.per100 == Nutrition(calories: 480, protein: 8, carbohydrates: 64, fat: 21))
        #expect(facts.perServing == Nutrition(calories: 120, protein: 2, carbohydrates: 16, fat: 5.3))
        #expect(facts.servingAmount == 25)
        #expect(facts.missingFields.isEmpty)
    }

    @Test func ocrSlipsInNumbersAreFixed() throws {
        let facts = try #require(
            NutritionLabelParser.parse([
                "Per 100 g",
                "Energy (kcal) 4O5",
                "Protein (g) l2.5",
                "Carbohydrate (g) 6I",
                "Fat (g) Og",
            ]))
        #expect(facts.per100 == Nutrition(calories: 405, protein: 12.5, carbohydrates: 61, fat: 0))
    }

    @Test func decimalCommasAndThousandsSeparators() throws {
        let facts = try #require(
            NutritionLabelParser.parse([
                "per 100 g",
                "Energy 1,894 kJ / 448 kcal",
                "Fat 11,8 g",
                "Carbohydrate 78,4 g",
                "Protein 7,0 g",
            ]))
        #expect(facts.per100 == Nutrition(calories: 448, protein: 7, carbohydrates: 78.4, fat: 11.8))
    }

    @Test func kilojoulesAloneAreConverted() throws {
        let facts = try #require(NutritionLabelParser.parse(["Per 100 g", "Energy (kJ) 1000", "Protein (g) 5"]))
        #expect(abs((facts.per100?.calories ?? 0) - 239.0) < 0.1)
        #expect(facts.missingFields == [.carbohydrates, .fat])
    }

    @Test func wrongKcalLosesToKilojoulesThatMatchTheMacros() throws {
        let facts = try #require(
            NutritionLabelParser.parse([
                "Per 100 ml", "Energy 194 kJ / 463 kcal", "Carbohydrate 11 g", "Protein 0 g", "Fat 0 g",
            ]))
        #expect(abs((facts.per100?.calories ?? 0) - 46.4) < 0.1)
        #expect(facts.per100Unit == .milliliter)
    }

    @Test func bilingualLabelIgnoresDevanagari() throws {
        let facts = try #require(
            NutritionLabelParser.parse([
                "प्रति 100 ग्राम / Per 100 g",
                "ऊर्जा / Energy (kcal) 492",
                "प्रोटीन / Protein (g) 4.7",
                "कार्बोहाइड्रेट / Carbohydrate (g) 73.4",
                "कुल वसा / Total Fat (g) 19.9",
            ]))
        #expect(facts.per100 == Nutrition(calories: 492, protein: 4.7, carbohydrates: 73.4, fat: 19.9))
    }

    @Test func usLabelIsPerServing() throws {
        let facts = try #require(
            NutritionLabelParser.parse([
                "Nutrition Facts",
                "8 servings per container",
                "Serving size 2/3 cup (55g)",
                "Amount per serving",
                "Calories 230",
                "Total Fat 8g 10%",
                "Saturated Fat 1g 5%",
                "Total Carbohydrate 37g 13%",
                "Protein 3g",
            ]))
        #expect(facts.per100 == nil)
        #expect(facts.perServing == Nutrition(calories: 230, protein: 3, carbohydrates: 37, fat: 8))
        #expect(facts.servingAmount == 55)
        #expect(facts.servingLabel == "2/3 cup (55g)")
    }

    @Test func missingFieldsAreReportedNotGuessed() throws {
        let facts = try #require(NutritionLabelParser.parse(["Per 100 g", "Energy (kcal) 390", "Carbohydrate (g) 97"]))
        #expect(facts.missingFields == [.protein, .fat])
        #expect(facts.per100?.protein == 0)
    }

    @Test func noValuesMeansNoFacts() {
        #expect(NutritionLabelParser.parse([]) == nil)
        #expect(
            NutritionLabelParser.parse(["Ingredients: wheat flour, sugar, edible oil", "Best before 6 months"]) == nil)
    }

    @Test func subRowsNeverOverwriteTheirParent() throws {
        let facts = try #require(
            NutritionLabelParser.parse([
                "Per 100 g", "Total Fat (g) 20", "Saturated fatty acids (g) 9", "Trans fat (g) 0.1",
                "Monounsaturated fat (g) 6",
            ]))
        #expect(facts.per100?.fat == 20)
    }
}
