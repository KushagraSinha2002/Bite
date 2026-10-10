import BiteDomain
import BiteTestSupport
import CoreGraphics
import Foundation
import FoundationModels
import Testing

@testable import BiteServices

struct RecognitionTests {
    private let catalog: FoodCatalog
    private let roti: Food
    private let dal: Food
    private let rice: Food

    init() throws {
        catalog = try FoodCatalog.bundled()
        roti = try #require(catalog.food(id: "roti"))
        dal = try #require(catalog.food(id: "dal"))
        rice = try #require(catalog.food(id: "rice"))
    }

    private func recognized(
        _ food: Food, servings: Double = 1, source: RecognizedFood.PortionSource = .typical, score: Double = 0.9,
        recognizer: RecognizedFood.Recognizer = .onDeviceModel
    ) -> RecognizedFood {
        RecognizedFood(
            food: food, servings: servings, serving: food.typicalServing, portionSource: source, identityScore: score,
            recognizer: recognizer)
    }

    @Test func portionCountsCountedFoodsAndUsesContainersForOthers() {
        let rotis = PortionEstimator.estimate(food: roti, count: 3, container: "plate", size: .large)
        #expect(rotis.servings == 3)
        #expect(rotis.serving.label == "1 roti")
        #expect(rotis.source == .count)

        let dalBowl = PortionEstimator.estimate(food: dal, count: 2, container: "Bowl", size: .small)
        #expect(dalBowl.servings == 0.7)
        #expect(dalBowl.serving.label == "1 bowl")
        #expect(dalBowl.source == .container)

        let dalUnknown = PortionEstimator.estimate(food: dal, count: nil, container: "glass", size: nil)
        #expect(dalUnknown.servings == 1)
        #expect(dalUnknown.serving == dal.typicalServing)
        #expect(dalUnknown.source == .typical)
    }

    @Test func plateReaderResolvesNamesCountsAndCertainty() throws {
        let content = try GeneratedContent(
            json: """
                {"items": [
                    {"name": "Roti", "count": 2, "certainty": "certain"},
                    {"name": "Something else", "otherName": "toor dal tadka", "container": "katori", "certainty": "likely"},
                    {"name": "Roti", "count": 1, "certainty": "unsure"},
                    {"name": "Something else", "otherName": "mystery stew", "certainty": "certain"}
                ]}
                """)

        let foods = FoundationModelsPlateReader.foods(in: content, catalog: catalog, recognizer: .onDeviceModel)

        #expect(foods.map(\.food.id) == ["roti", "dal"])
        #expect(foods[0].servings == 2)
        #expect(foods[0].portionSource == .count)
        #expect(foods[0].identityScore == 0.9)
        #expect(foods[1].serving.label == "1 katori")
        #expect(abs(foods[1].identityScore - 0.7 * 0.8) < 1e-9, "partial matches are discounted")
    }

    @Test func plateReaderSchemaBuildsWithEveryCatalogName() throws {
        _ = try FoundationModelsPlateReader.schema(names: catalog.foods.map(\.name))
    }

    @Test func plateReaderErrorsMapToAnalysisErrors() {
        #expect(FoundationModelsPlateReader.analysisError(for: CancellationError()) == .cancelled)
        #expect(FoundationModelsPlateReader.analysisError(for: CocoaError(.fileNoSuchFile)) == .serviceUnavailable)
    }

    @Test func fusionBlendsAgreementAndAddsConfidentMisses() {
        let plate = DraftRecognition.Box(x: 0.1, y: 0.1, width: 0.4, height: 0.4)
        let bowl = DraftRecognition.Box(x: 0.6, y: 0.5, width: 0.3, height: 0.3)
        let regions = [
            FusedPhotoRecognizer.Region(probabilities: ["roti": 0.8, "rice": 0.1], top: (roti, 0.8), box: plate),
            FusedPhotoRecognizer.Region(probabilities: ["rice": 0.7], top: (rice, 0.7), box: bowl),
        ]

        let fused = FusedPhotoRecognizer.fuse(
            named: [recognized(roti, score: 0.5), recognized(dal, score: 0.7)], regions: regions)

        #expect(fused.map(\.food.id) == ["roti", "dal", "rice"])
        #expect(abs(fused[0].identityScore - (0.6 * 0.5 + 0.4 * 0.8)) < 1e-9)
        #expect(fused[0].region == plate)
        #expect(fused[1].region == nil)
        #expect(fused[2].recognizer == .clip)
        #expect(fused[2].region == bowl)
        #expect(abs(fused[2].identityScore - 0.6 * 0.7) < 1e-9)
    }

    @Test func fusionIgnoresUnsureClassifierTops() {
        let regions = [FusedPhotoRecognizer.Region(probabilities: ["rice": 0.5], top: (rice, 0.5))]
        #expect(FusedPhotoRecognizer.fuse(named: [], regions: regions).isEmpty)
    }

    @Test func classifierRecognizerKeepsConfidentTopFood() async throws {
        let recognizer = ClassifierPhotoRecognizer(classifier: FixedClassifier(ranking: [(rice, 0.6), (dal, 0.3)]))
        let foods = try await recognizer.recognize(try Self.image())
        #expect(foods.map(\.food.id) == ["rice"])
        #expect(foods.first?.recognizer == .clip)
        #expect(foods.first?.portionSource == .typical)

        let unsure = ClassifierPhotoRecognizer(classifier: FixedClassifier(ranking: [(rice, 0.1)]))
        #expect(try await unsure.recognize(try Self.image()).isEmpty)
    }

    @Test func clipSoftmaxRanksTheClosestEmbedding() {
        let ranking = CLIPScoring.softmax(
            embedding: [2, 0], foods: [(roti, [0, 1]), (rice, [1, 0])], logitScale: 100)
        #expect(ranking.first?.food.id == "rice")
        #expect(abs(ranking.map(\.probability).reduce(0, +) - 1) < 1e-9)
    }

    @Test func calibratorAppliesCurvesAndPortionDefaults() {
        let calibrator = ConfidenceCalibrator(identity: [.onDeviceModel: .init(a: -10, b: 5)])
        #expect(calibrator.identityConfidence(of: recognized(roti, score: 0.5)).value == 0.5)
        #expect(calibrator.identityConfidence(of: recognized(roti, score: 0.9)).value > 0.95)
        #expect(calibrator.identityConfidence(of: recognized(roti, score: 0.3, recognizer: .clip)).value == 0.3)
        #expect(calibrator.portionConfidence(of: recognized(roti, source: .count)).value == 0.8)
        #expect(calibrator.portionConfidence(of: recognized(roti, source: .typical)).value == 0.35)
    }

    @Test func bundledCalibrationLoadsAndKeysByName() throws {
        let bundled = try ConfidenceCalibrator.bundled()
        #expect(bundled.portion[.depth] != nil)

        let fitted = ConfidenceCalibrator(
            version: 3, fittedOn: "v1-fm-vision-top", identity: [.onDeviceModel: .init(a: -6, b: 3)])
        let json = try #require(String(data: JSONEncoder().encode(fitted), encoding: .utf8))
        #expect(json.contains("\"onDeviceModel\":{"))
        #expect(try JSONDecoder().decode(ConfidenceCalibrator.self, from: Data(json.utf8)) == fitted)
        #expect(abs(fitted.identityConfidence(of: recognized(dal, score: 0.5)).value - 0.5) < 1e-9)
        #expect(fitted.identityConfidence(of: recognized(dal, score: 0.9)).value > 0.9)
        #expect(fitted.identityConfidence(of: recognized(dal, score: 0.9, recognizer: .clip)).value == 0.9)
    }

    @Test func analyzerFillsItemsFactsAndCalorieWeightedConfidence() async throws {
        let foods = [recognized(roti, servings: 2, source: .count, score: 0.9), recognized(dal, score: 0.6)]
        let analyzer = RecognitionPhotoAnalyzer(recognizer: FixedRecognizer(foods: foods))

        let draft = try await analyzer.draft(for: DraftPhoto(data: TestImages.jpeg()), source: .camera, now: .now)

        #expect(draft.meal.items.map(\.name) == ["Roti", "Dal"])
        #expect(draft.meal.items[0].portion == .servings(2, each: "1 roti"))
        #expect(draft.meal.items[0].provenance == .estimate)
        let rotiCalories = 0.8 * roti.per100.calories
        let dalCalories = dal.typicalServing.amount / 100 * dal.per100.calories
        #expect(abs((draft.meal.items[0].nutrition?.calories ?? 0) - rotiCalories) < 0.01)
        let expected = (rotiCalories * 0.8 + dalCalories * 0.35) / (rotiCalories + dalCalories)
        #expect(abs((draft.meal.overallConfidence?.value ?? 0) - expected) < 1e-6)
        #expect(draft.facts.count == 2)
        #expect(draft.newPhotos.count == 1)
        #expect(draft.meal.name == "Roti and Dal")
        #expect(draft.recognition?.suggestsAnotherAngle == true)
    }

    @Test func anotherAngleOnlyWhenSomethingIsUncertain() {
        func suggests(_ foods: [RecognizedFood]) -> Bool {
            var draft = MealDraft(meal: Meal())
            RecognitionPhotoAnalyzer.fill(&draft, with: foods, calibrator: ConfidenceCalibrator())
            return draft.recognition?.suggestsAnotherAngle ?? false
        }
        #expect(!suggests([recognized(roti, servings: 2, source: .count)]))
        #expect(!suggests([recognized(dal, source: .depth)]))
        #expect(suggests([recognized(dal, source: .typical)]))
        #expect(suggests([recognized(roti, source: .count, score: 0.3)]))
    }

    @Test func secondLookMergesNamesAndCountsIntoLowConfidencePhotos() async throws {
        let unsure = [recognized(roti, source: .typical, score: 0.3), recognized(rice, score: 0.3)]
        let named = [
            recognized(roti, servings: 3, source: .count, score: 0.9, recognizer: .privateCloudCompute),
            recognized(dal, score: 0.7, recognizer: .privateCloudCompute),
        ]
        let analyzer = RecognitionPhotoAnalyzer(
            recognizer: FixedRecognizer(foods: unsure), secondLook: FixedSecondLook(result: .foods(named)))

        let draft = try await analyzer.draft(for: DraftPhoto(data: TestImages.jpeg()), source: .camera, now: .now)

        #expect(draft.meal.items.map(\.name) == ["Roti", "Rice", "Dal"])
        #expect(draft.meal.items[0].portion == .servings(3, each: "1 roti"))
        #expect(draft.meal.items[0].identityConfidence == Confidence(0.9))
        #expect(draft.meal.items[1].identityConfidence == Confidence(0.3))
        let checked = draft.meal.items.map { draft.recognition?.isCheckedInCloud($0.id) == true }
        #expect(checked == [true, false, true])
    }

    @Test func secondLookIsOnlyAskedAboutLowConfidenceAndReportsTheLimit() async throws {
        let photo = DraftPhoto(data: try TestImages.jpeg())
        let sure = RecognitionPhotoAnalyzer(
            recognizer: FixedRecognizer(foods: [recognized(dal, source: .depth)]),
            secondLook: FixedSecondLook(result: .limitReached))
        #expect(try await sure.draft(for: photo, source: .camera, now: .now).recognition?.cloudCheck == nil)

        let unsure = RecognitionPhotoAnalyzer(
            recognizer: FixedRecognizer(foods: [recognized(rice, score: 0.3)]),
            secondLook: FixedSecondLook(result: .limitReached))
        let limited = try await unsure.draft(for: photo, source: .camera, now: .now)
        #expect(limited.recognition?.cloudCheck == .limitReached)
        #expect(limited.meal.items.map(\.name) == ["Rice"])
    }

    @Test func plateReaderAsksForNamesAndCountsOnlyWhenTold() throws {
        let names = catalog.foods.map(\.name)
        let full = try FoundationModelsPlateReader.schema(names: names).debugDescription
        let brief = try FoundationModelsPlateReader.schema(names: names, namesAndCountsOnly: true).debugDescription
        #expect(full.contains("container"))
        #expect(!brief.contains("container"))
        #expect(!brief.contains("Size"))
        #expect(brief.contains("count"))
    }

    @Test func analyzerThrowsWhenNothingIsRecognised() async throws {
        let analyzer = RecognitionPhotoAnalyzer(recognizer: FixedRecognizer(foods: []))
        await #expect(throws: AnalysisError.noFoodDetected) {
            try await analyzer.draft(for: DraftPhoto(data: TestImages.jpeg()), source: .camera, now: .now)
        }
    }

    @Test func stubVariantKeepsThePhotoAndNamesNothing() async throws {
        let analyzer = try await RecognitionVariant.stub.analyzer(catalog: catalog, models: .temporaryDirectory)
        let draft = try await analyzer.analyze(.photo(DraftPhoto(data: TestImages.jpeg()), source: .camera))
        #expect(draft.meal.items.isEmpty)
        #expect(draft.newPhotos.count == 1)
    }

    @Test func depthVolumeMeasuresWhatStandsAboveTheTable() throws {
        let size = 200
        var depths = [Float](repeating: 0.4, count: size * size)
        for row in 80..<120 {
            for column in 80..<120 {
                depths[row * size + column] = 0.37
            }
        }
        let map = DepthMap(width: size, height: size, depths: depths, fx: 200, fy: 200, cx: 100, cy: 100)

        let volume = try #require(map.volumeAboveTable())

        let side = 40 * 0.37 / 200
        #expect(abs(volume - side * side * 0.03 * 1_000_000) < 5)
    }

    @Test func depthVolumeNeedsATable() throws {
        let map = DepthMap(
            width: 20, height: 20, depths: [Float](repeating: .nan, count: 400), fx: 20, fy: 20, cx: 10, cy: 10)
        #expect(map.volumeAboveTable() == nil)
        #expect(DepthMap.read(from: try TestImages.jpeg()) == nil)
    }

    @Test func depthSetsTheSingleUncountedFoodsPortion() {
        let bowl = dal.typicalServing.amount
        let measured = DepthPortion.apply(volume: bowl * 1.5 / DepthPortion.fillFactor, to: [recognized(dal)])
        #expect(measured[0].servings == 1.5)
        #expect(measured[0].portionSource == .depth)

        let several = [recognized(dal), recognized(rice)]
        #expect(DepthPortion.apply(volume: bowl, to: several) == several)
        let counted = [recognized(roti, servings: 2, source: .count)]
        #expect(DepthPortion.apply(volume: 500, to: counted) == counted)
        #expect(DepthPortion.apply(volume: bowl * 20, to: [recognized(dal)])[0].portionSource == .typical)
    }

    @Test func liveAnalyzerRecognisesPhotosAndKeepsThemWhenUnavailable() async throws {
        func analyzer(_ recognizer: any PhotoRecognizing) -> LiveMealAnalyzer {
            LiveMealAnalyzer(
                mealStore: FakeMealStore(), productLookup: FakeProductLookup(),
                labelReader: FakeLabelReader(result: .failure(.labelUnreadable)),
                photoRecognizer: recognizer)
        }
        let photo = MealInput.photo(DraftPhoto(data: try TestImages.jpeg()), source: .camera)

        let recognised = try await analyzer(FixedRecognizer(foods: [recognized(dal)])).analyze(photo)
        #expect(recognised.meal.items.map(\.name) == ["Dal"])

        let kept = try await analyzer(FailingRecognizer(error: .serviceUnavailable)).analyze(photo)
        #expect(kept.meal.items.isEmpty)
        #expect(kept.newPhotos.count == 1)

        await #expect(throws: AnalysisError.noFoodDetected) {
            try await analyzer(FailingRecognizer(error: .noFoodDetected)).analyze(photo)
        }
    }

    private static func image() throws -> CGImage {
        try ImageDownsampler.cgImage(from: TestImages.jpeg(), maxPixelSize: 64)
    }
}

private struct FixedRecognizer: PhotoRecognizing {
    let foods: [RecognizedFood]

    func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] {
        foods
    }
}

private struct FixedSecondLook: SecondLooking {
    let result: SecondLookResult

    func secondLook(at image: CGImage) async -> SecondLookResult {
        result
    }
}

private struct FailingRecognizer: PhotoRecognizing {
    let error: AnalysisError

    func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] {
        throw error
    }
}

private struct FixedClassifier: FoodImageClassifying {
    let ranking: [(food: Food, probability: Double)]

    func probabilities(for image: CGImage) async throws -> [(food: Food, probability: Double)] {
        ranking
    }
}
