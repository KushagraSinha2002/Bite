import BiteDomain
import BiteServices
import Foundation
import Testing

struct BenchmarkLibraryTests {
    private let root = URL.temporaryDirectory.appending(
        path: "Benchmark-\(UUID().uuidString)", directoryHint: .isDirectory)

    @Test func savedMealsReadBackOldestFirstWithTheirPhotos() throws {
        let library = BenchmarkLibrary(root: root)
        defer { try? FileManager.default.removeItem(at: root) }
        let later = BenchmarkMeal(
            capturedAt: Date(timeIntervalSince1970: 2_000), cuisine: .coffee,
            photos: [.init(file: "top.heic", angle: .top, hasDepth: true)],
            items: [.init(name: "Cappuccino", grams: 180)]
        )
        let earlier = BenchmarkMeal(
            capturedAt: Date(timeIntervalSince1970: 1_000), cuisine: .indian,
            items: [.init(name: "Roti", grams: 80, count: 2), .init(name: "Dal", grams: 150)]
        )
        try library.save(later, photos: ["top.heic": Data([1, 2, 3])])
        try library.save(earlier, photos: [:])

        let meals = try library.meals()

        #expect(meals == [earlier, later])
        #expect(try Data(contentsOf: library.folder(for: later.id).appending(path: "top.heic")) == Data([1, 2, 3]))
        #expect(earlier.totalGrams == 230)
    }

    @Test func manifestListsEveryMealAndDeletingRemovesTheFolder() throws {
        let library = BenchmarkLibrary(root: root)
        defer { try? FileManager.default.removeItem(at: root) }
        let meal = BenchmarkMeal(capturedAt: .now, cuisine: .salad, items: [.init(name: "Greek salad", grams: 210)])
        try library.save(meal, photos: [:])

        let manifest = try BenchmarkLibrary.decoder.decode(
            [BenchmarkMeal].self, from: Data(contentsOf: library.writeManifest()))
        try library.delete(meal.id)

        #expect(manifest.map(\.id) == [meal.id])
        #expect(try library.meals().isEmpty)
    }

    @Test func referenceNutritionUsesCatalogValuesAndDensity() {
        let rice = Food(
            id: "rice", name: "Rice", group: .indian, per100: Nutrition(calories: 130, protein: 2.7, carbohydrates: 28),
            servings: [.init(label: "1 katori", amount: 150)], source: "test")
        let milk = Food(
            id: "milk", name: "Milk", group: .coffee, per100Unit: .milliliter,
            per100: Nutrition(calories: 60, protein: 3, carbohydrates: 5, fat: 3),
            servings: [.init(label: "1 cup", amount: 200)], density: 1.03, source: "test")
        let catalog = ["rice": rice, "milk": milk]
        let meal = BenchmarkMeal(
            capturedAt: .now, cuisine: .indian,
            items: [.init(name: "Rice", foodID: "rice", grams: 200), .init(name: "Milk", foodID: "milk", grams: 103)]
        )
        let unmatched = BenchmarkMeal(capturedAt: .now, cuisine: .indian, items: [.init(name: "Mystery", grams: 50)])

        let reference = meal.referenceNutrition(in: catalog)

        #expect(abs((reference?.calories ?? 0) - (260 + 60)) < 0.001)
        #expect(unmatched.referenceNutrition(in: catalog) == nil)
    }
}
