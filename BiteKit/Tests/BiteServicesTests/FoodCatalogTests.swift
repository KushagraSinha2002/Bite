import BiteDomain
import BiteServices
import Foundation
import Testing

struct FoodCatalogTests {
    private let catalog: FoodCatalog

    init() throws {
        catalog = try FoodCatalog.bundled()
    }

    @Test func bundledCatalogCoversEveryLaunchCuisine() {
        #expect(catalog.foods.count >= 150)
        for group in CuisineGroup.allCases {
            #expect(catalog.foods.count(where: { $0.group == group }) >= 15, "\(group)")
        }
    }

    @Test func everyEntryIsPlausibleAndUsable() {
        for food in catalog.foods {
            #expect(NutritionCheck.check(food.per100) == .plausible, "\(food.id)")
            #expect(food.per100.calories <= 900, "\(food.id)")
            #expect(!food.servings.isEmpty, "\(food.id)")
            #expect(food.servings.allSatisfy { $0.amount > 0 && !$0.label.isEmpty }, "\(food.id)")
            #expect(food.source.hasPrefix("USDA FDC") || food.source.hasPrefix("Recipe from USDA FDC"), "\(food.id)")
            #expect((0.9...1.2).contains(food.density), "\(food.id)")
        }
    }

    @Test func idsNamesAndAliasesAreUnique() {
        #expect(Set(catalog.foods.map(\.id)).count == catalog.foods.count)
        var owners: [String: String] = [:]
        for food in catalog.foods {
            for key in Set([food.name.lowercased()] + food.aliases) {
                #expect(owners[key] == nil, "'\(key)' is used by \(owners[key] ?? "") and \(food.id)")
                owners[key] = food.id
            }
        }
    }

    @Test(arguments: [
        ("Rotis", "roti"),
        ("Masala Dosa", "masala-dosa"),
        ("café latte", "latte"),
        ("Chapati", "roti"),
        ("chai", "masala-chai"),
    ])
    func matchesNamesAliasesAndPluralsExactly(name: String, id: String) {
        let match = catalog.match(name)
        #expect(match?.food.id == id)
        #expect(match?.kind == .exact)
    }

    @Test func matchesTheLongestNameInsideALongerDescription() {
        #expect(catalog.match("homemade dal with ghee")?.food.id == "dal")
        #expect(catalog.match("crispy masala dosa, restaurant")?.food.id == "masala-dosa")
        #expect(catalog.match("2 idlis")?.kind == .partial)
        #expect(catalog.match("2 idlis")?.food.id == "idli")
    }

    @Test func unknownNamesDoNotMatch() {
        #expect(catalog.match("") == nil)
        #expect(catalog.match("mystery stew") == nil)
    }

    @Test func benchmarkReferenceUsesTheCatalog() throws {
        let meal = BenchmarkMeal(
            capturedAt: .now, cuisine: .indian,
            items: [.init(name: "Rice", foodID: "rice", grams: 150), .init(name: "Dal", foodID: "dal", grams: 150)]
        )
        let rice = try #require(catalog.food(id: "rice"))
        let dal = try #require(catalog.food(id: "dal"))

        let reference = try #require(meal.referenceNutrition(in: catalog.foodsByID))

        #expect(abs(reference.calories - 1.5 * (rice.per100.calories + dal.per100.calories)) < 0.001)
    }
}
