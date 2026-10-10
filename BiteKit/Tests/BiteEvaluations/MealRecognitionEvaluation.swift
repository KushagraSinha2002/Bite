import BiteDomain
import BiteServices
import Evaluations
import Foundation

/// One benchmark meal photo with its weighed truth.
struct BenchmarkSample: SampleProtocol {
    var meal: BenchmarkMeal
    var photoPath: String
    var reference: MealPrediction

    var input: String { "\(meal.cuisine.rawValue) \(meal.id) \(URL(filePath: photoPath).lastPathComponent)" }
    var expected: MealPrediction? { reference }
}

extension Metric {
    static let identityRecall = Metric("identity-recall")
    static let identityPrecision = Metric("identity-precision")
    static let calorieError = Metric("calorie-error")
    static let portionError = Metric("portion-error")
    static let latency = Metric("latency")
}

/// Runs a recognizer over benchmark photos and scores each against the weighed truth.
struct MealRecognitionEvaluation: Evaluation {
    let samples: [BenchmarkSample]
    let analyzer: any MealAnalyzing
    let catalog: FoodCatalog
    let rows: RowCollector

    var dataset: ArrayLoader<BenchmarkSample> {
        ArrayLoader(samples: samples)
    }

    func subject(from sample: BenchmarkSample) async throws -> ModelSubject<MealPrediction> {
        let data = try Data(contentsOf: URL(filePath: sample.photoPath))
        let clock = ContinuousClock()
        let start = clock.now
        let draft: MealDraft?
        do {
            draft = try await analyzer.analyze(.photo(DraftPhoto(data: data), source: .camera))
        } catch .noFoodDetected {
            draft = nil
        }
        let latency = (clock.now - start) / .seconds(1)
        let prediction =
            draft.map { MealPrediction(draft: $0, latency: latency, catalog: catalog) }
            ?? MealPrediction(items: [], calories: nil, latency: latency)
        await rows.append(
            BenchmarkRow(
                mealID: sample.meal.id, cuisine: sample.meal.cuisine, prediction: prediction,
                score: BenchmarkScore(prediction: prediction, reference: sample.reference)))
        return ModelSubject(value: prediction)
    }

    var evaluators: Evaluators {
        Evaluator { (sample: BenchmarkSample, subject: ModelSubject<MealPrediction>) in
            Metric.identityRecall.scoring(Self.score(sample, subject).identityRecall)
        }
        Evaluator { (sample: BenchmarkSample, subject: ModelSubject<MealPrediction>) in
            Metric.identityPrecision.scoring(Self.score(sample, subject).identityPrecision)
        }
        Evaluator { (sample: BenchmarkSample, subject: ModelSubject<MealPrediction>) in
            Self.score(sample, subject).calorieError.map { Metric.calorieError.scoring($0) }
                ?? Metric.calorieError.ignore(rationale: "No calorie estimate or reference")
        }
        Evaluator { (sample: BenchmarkSample, subject: ModelSubject<MealPrediction>) in
            Self.score(sample, subject).portionError.map { Metric.portionError.scoring($0) }
                ?? Metric.portionError.ignore(rationale: "No correctly named food with a portion")
        }
        Evaluator { (_: BenchmarkSample, subject: ModelSubject<MealPrediction>) in
            Metric.latency.scoring(subject.value.latency)
        }
    }

    func aggregateMetrics(using aggregator: inout MetricsAggregator) {
        aggregator.computeMean(of: .identityRecall)
        aggregator.computeMean(of: .identityPrecision)
        aggregator.computeMean(of: .calorieError)
        aggregator.computeMedian(of: .calorieError)
        aggregator.computeMean(of: .portionError)
        aggregator.computeMedian(of: .latency)
        aggregator.custom(of: .latency, label: "p90") { BenchmarkStatistics.percentile(90, of: $0) ?? 0 }
    }

    private static func score(_ sample: BenchmarkSample, _ subject: ModelSubject<MealPrediction>) -> BenchmarkScore {
        BenchmarkScore(prediction: subject.value, reference: sample.reference)
    }
}

/// Collects scored rows while the evaluation runs, for the per-cuisine report.
actor RowCollector {
    private(set) var rows: [BenchmarkRow] = []

    func append(_ row: BenchmarkRow) {
        rows.append(row)
    }
}
