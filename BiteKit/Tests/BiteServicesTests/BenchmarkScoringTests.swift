import BiteDomain
import BiteServices
import Foundation
import Testing

struct BenchmarkScoringTests {
    private let catalog: FoodCatalog
    private let meal = BenchmarkMeal(
        capturedAt: .now, cuisine: .indian,
        items: [.init(name: "Rice", grams: 150), .init(name: "Dal", grams: 150), .init(name: "Roti", grams: 80)]
    )

    init() throws {
        catalog = try FoodCatalog.bundled()
    }

    @Test func referenceResolvesNamesAndComputesCatalogCalories() throws {
        let reference = MealPrediction(reference: meal, catalog: catalog)
        let rice = try #require(catalog.food(id: "rice"))
        let dal = try #require(catalog.food(id: "dal"))
        let roti = try #require(catalog.food(id: "roti"))
        let expected = 1.5 * rice.per100.calories + 1.5 * dal.per100.calories + 0.8 * roti.per100.calories

        #expect(reference.items.map(\.foodID) == ["rice", "dal", "roti"])
        #expect(abs((reference.calories ?? 0) - expected) < 0.001)
    }

    @Test func draftPortionsBecomeGramsThroughCatalogServings() {
        let draft = MealDraft(
            meal: Meal(
                loggedAt: .now, source: .camera,
                items: [
                    MealItem(name: "Chawal", portion: Portion(amount: 1, unit: .serving, label: "1 katori")),
                    MealItem(name: "Rotis", portion: .servings(2, each: "1 roti"), identityConfidence: Confidence(0.9)),
                    MealItem(name: "Latte", portion: Portion(amount: 200, unit: .milliliter)),
                ]
            )
        )

        let prediction = MealPrediction(draft: draft, latency: 1.2, catalog: catalog)

        #expect(prediction.items.map(\.foodID) == ["rice", "roti", "latte"])
        #expect(prediction.items.map(\.grams) == [150, 80, 206])
        #expect(prediction.items[1].confidence == 0.9)
        #expect(prediction.calories != nil)
    }

    @Test func scoreCountsIdentityPortionAndCalorieError() {
        let reference = MealPrediction(reference: meal, catalog: catalog)
        let prediction = MealPrediction(
            items: [
                .init(name: "Rice", foodID: "rice", grams: 180, confidence: 0.9),
                .init(name: "Dal", foodID: "dal", grams: 120, confidence: 0.7),
                .init(name: "Raita", foodID: "raita", grams: 100, confidence: 0.4),
            ],
            calories: (reference.calories ?? 0) * 1.1, latency: 2
        )

        let score = BenchmarkScore(prediction: prediction, reference: reference)

        #expect(abs(score.identityRecall - 2.0 / 3) < 0.001)
        #expect(abs(score.identityPrecision - 2.0 / 3) < 0.001)
        #expect(abs((score.portionError ?? 0) - 0.2) < 0.001)
        #expect(abs((score.calorieError ?? 0) - 0.1) < 0.001)
        #expect(score.calibrationPoints.map(\.isCorrect) == [true, true, false])
    }

    @Test func emptyPredictionScoresZeroWithoutCalorieError() {
        let score = BenchmarkScore(
            prediction: MealPrediction(items: [], calories: nil, latency: 0.5),
            reference: MealPrediction(reference: meal, catalog: catalog))

        #expect(score.identityRecall == 0)
        #expect(score.identityPrecision == 0)
        #expect(score.calorieError == nil)
        #expect(score.portionError == nil)
    }

    @Test func percentilesUseNearestRank() {
        let values = (1...10).map(Double.init)

        #expect(BenchmarkStatistics.percentile(50, of: values) == 5)
        #expect(BenchmarkStatistics.percentile(90, of: values) == 9)
        #expect(BenchmarkStatistics.percentile(100, of: values) == 10)
        #expect(BenchmarkStatistics.percentile(90, of: []) == nil)
    }

    @Test func reportSummarisesEachCuisineAndTheCalibrationTable() {
        let reference = MealPrediction(reference: meal, catalog: catalog)
        let good = MealPrediction(
            items: [.init(name: "Rice", foodID: "rice", grams: 150, confidence: 0.95)], calories: reference.calories,
            latency: 1)
        let rows = [
            BenchmarkRow(
                mealID: meal.id, cuisine: .indian, prediction: good,
                score: BenchmarkScore(prediction: good, reference: reference)),
            BenchmarkRow(
                mealID: UUID(), cuisine: .coffee, prediction: good,
                score: BenchmarkScore(prediction: good, reference: reference)),
        ]

        let report = BenchmarkReport(variant: "test", device: "iPhone16,2", rows: rows)

        #expect(report.byCuisine.map(\.0) == [.indian, .coffee])
        #expect(report.overall.meals == 2)
        #expect(report.calibrationTable.last?.count == 2)
        #expect(report.calibrationTable.last?.accuracy == 1)
        #expect(report.markdown.contains("| All | 2 |"))
    }
}
