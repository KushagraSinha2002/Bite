import BiteDomain
import Foundation
import FoundationModels
import Testing

@testable import BiteServices

struct DescriptionResolutionTests {
    private let catalog: FoodCatalog

    init() throws {
        catalog = try FoodCatalog.bundled()
    }

    private func resolve(_ description: String) throws -> (item: MealItem, facts: NutritionFacts) {
        let item = try #require(MealDescriptionParser.items(from: description).first)
        return try #require(catalog.resolve(item))
    }

    @Test func countsBecomeServingsOfTheCatalogsServing() throws {
        let roti = try #require(catalog.food(id: "roti"))
        let resolved = try resolve("3 chapatis")

        #expect(resolved.item.name == "Roti")
        #expect(resolved.item.portion == .servings(3, each: "1 roti"))
        #expect(resolved.item.nutrition == roti.nutrition(amount: 120))
        #expect(resolved.item.identityConfidence?.value == 0.9)
        #expect(resolved.item.portionConfidence?.value == 0.7)
        #expect(resolved.facts.servingLabel == "1 roti")
    }

    @Test func namedServingIsUsedWhenTheCatalogListsIt() throws {
        let resolved = try resolve("1 bowl dal")
        #expect(resolved.item.portion == .servings(1, each: "1 bowl"))
        #expect(resolved.facts.servingAmount == 250)
    }

    @Test func statedWeightIsKeptAndTrusted() throws {
        let rice = try #require(catalog.food(id: "rice"))
        let resolved = try resolve("200g rice")

        #expect(resolved.item.portion == Portion(amount: 200, unit: .gram))
        #expect(resolved.item.nutrition == rice.nutrition(amount: 200))
        #expect(resolved.item.portionConfidence?.value == 0.9)
    }

    @Test func noPortionMeansOneTypicalServingWithLowConfidence() throws {
        let resolved = try resolve("dal")
        #expect(resolved.item.portion == .servings(1, each: "1 katori"))
        #expect(resolved.item.portionConfidence?.value == 0.35)
    }

    @Test func partialMatchKeepsTheUsersWords() throws {
        let resolved = try resolve("homemade dal with extra ghee")
        #expect(resolved.item.name == "Homemade dal")
        #expect(resolved.item.identityConfidence?.value == 0.6)
    }

    @Test func unknownFoodIsNotResolved() {
        #expect(catalog.resolve(MealItem(name: "Mystery stew")) == nil)
    }

    @Test func modelOutputBuildsTheSamePortionsAsThePhase1Parser() throws {
        let content = try GeneratedContent(
            json: """
                {"items": [
                    {"name": "masala dosa", "quantity": 2, "unit": "piece"},
                    {"name": "filter coffee", "quantity": 200, "unit": "ml"},
                    {"name": "  chutney. "},
                    {"name": "..."}
                ]}
                """)
        let parsed = try FoundationModelsDescriptionParser.ParsedMeal(content)

        let items = FoundationModelsDescriptionParser.items(from: parsed)

        #expect(items.map(\.name) == ["Masala dosa", "Filter coffee", "Chutney"])
        #expect(items[0].portion == MealDescriptionParser.items(from: "2 pieces masala dosa").first?.portion)
        #expect(items[1].portion == Portion(amount: 200, unit: .milliliter))
        #expect(items[2].portion == Portion())
    }
}
