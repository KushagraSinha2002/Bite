import BiteDomain
import Foundation
import Testing

@testable import BiteServices

struct MealDescriptionParserTests {
    private func parse(_ text: String) -> [(String, Portion)] {
        MealDescriptionParser.items(from: text).map { ($0.name, $0.portion) }
    }

    @Test func splitsOnWithAndCommas() {
        let items = MealDescriptionParser.items(from: "2 dosa with sambar and chutney")
        #expect(items.map(\.name) == ["Dosa", "Sambar", "Chutney"])
        #expect(items.map(\.position) == [0, 1, 2])
        #expect(items.first?.portion == Portion(amount: 2, unit: .serving))
        #expect(items.allSatisfy { $0.nutrition == nil })
    }

    @Test func spokenFillersAndTrailingCounts() {
        let items = parse("um so I had two idlis and gulab jamun 2, rice 200g")
        #expect(items.map(\.0) == ["Idlis", "Gulab jamun", "Rice"])
        #expect(
            items.map(\.1) == [
                Portion(amount: 2, unit: .serving), Portion(amount: 2, unit: .serving),
                Portion(amount: 200, unit: .gram),
            ])
    }

    @Test func quantityOnlyNamesAreNotFoods() {
        #expect(MealDescriptionParser.isOnlyQuantity("Bowl"))
        #expect(MealDescriptionParser.isOnlyQuantity("half plate"))
        #expect(MealDescriptionParser.isOnlyQuantity("2 pieces"))
        #expect(!MealDescriptionParser.isOnlyQuantity("Pav"))
        #expect(!MealDescriptionParser.isOnlyQuantity("plate of poha"))
    }

    @Test func otherSeparators() {
        #expect(
            parse("rice, dal + curd; salad & papad\nchaas").map(\.0) == [
                "Rice", "Dal", "Curd", "Salad", "Papad", "Chaas",
            ])
    }

    @Test func gramsAndMillilitres() {
        let items = parse("200g paneer tikka, 1.5 l water, 250 ml lassi, half kg rice")
        #expect(items[0] == ("Paneer tikka", Portion(amount: 200, unit: .gram)))
        #expect(items[1] == ("Water", Portion(amount: 1500, unit: .milliliter)))
        #expect(items[2] == ("Lassi", Portion(amount: 250, unit: .milliliter)))
        #expect(items[3] == ("Rice", Portion(amount: 500, unit: .gram)))
    }

    @Test func naturalUnitsCountServingsOfOne() {
        let items = parse("a cup of chai with two slices of toast and half a bowl of dal")
        #expect(items[0] == ("Chai", Portion(amount: 1, unit: .serving, label: "1 cup")))
        #expect(items[1] == ("Toast", Portion(amount: 2, unit: .serving, label: "1 slice")))
        #expect(items[2] == ("Dal", Portion(amount: 0.5, unit: .serving, label: "1 bowl")))
        #expect(parse("3 pcs samosa").first?.1 == Portion(amount: 3, unit: .serving, label: "1 piece"))
        #expect(parse("2 servings khichdi").first?.1 == Portion(amount: 2, unit: .serving))
    }

    @Test func fractionsAndMixedNumbers() {
        let items = parse("1/2 cup oats, 1 1/2 roti")
        #expect(items[0] == ("Oats", Portion(amount: 0.5, unit: .serving, label: "1 cup")))
        #expect(items[1] == ("Roti", Portion(amount: 1.5, unit: .serving)))
    }

    @Test func unitWithoutQuantityIsOne() {
        #expect(parse("bowl of poha").first?.1 == Portion(amount: 1, unit: .serving, label: "1 bowl"))
    }

    @Test func noQuantityLeavesPortionOpen() {
        #expect(parse("Pav bhaji").first?.1 == Portion())
        #expect(parse("Pav bhaji").first?.0 == "Pav bhaji")
    }

    @Test func emptyOrNumbersOnlyGivesNothing() {
        #expect(MealDescriptionParser.items(from: "").isEmpty)
        #expect(MealDescriptionParser.items(from: "  ,  and ").isEmpty)
        #expect(MealDescriptionParser.items(from: "2 cups").isEmpty)
    }

    /// The phrase the Phase 1 checklist dictates.
    @Test func checklistDictation() {
        let items = parse("two rotis, dal and a glass of lassi")
        #expect(items.count == 3)
        #expect(items[0] == ("Rotis", Portion(amount: 2, unit: .serving)))
        #expect(items[1] == ("Dal", Portion()))
        #expect(items[2] == ("Lassi", Portion(amount: 1, unit: .serving, label: "1 glass")))
    }

    @Test func spokenFillersAreDropped() {
        let items = parse("Two routies, and the.")
        #expect(items.count == 1)
        #expect(items.first?.0 == "Routies")
        #expect(items.first?.1 == Portion(amount: 2, unit: .serving))
        #expect(parse("the dal and um rice").map(\.0) == ["Dal", "Rice"])
        #expect(parse("some curd, uh, also papad").map(\.0) == ["Curd", "Papad"])
    }
}
