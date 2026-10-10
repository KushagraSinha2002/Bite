import BiteDomain
import Foundation

/// One scored benchmark meal.
public struct BenchmarkRow: Hashable, Sendable, Codable {
    /// The meal's id.
    public var mealID: UUID
    /// The meal's cuisine group.
    public var cuisine: CuisineGroup
    /// What the recognizer predicted.
    public var prediction: MealPrediction
    /// How it scored.
    public var score: BenchmarkScore

    /// Creates a row.
    public init(mealID: UUID, cuisine: CuisineGroup, prediction: MealPrediction, score: BenchmarkScore) {
        self.mealID = mealID
        self.cuisine = cuisine
        self.prediction = prediction
        self.score = score
    }
}

/// A benchmark run's summary per cuisine group and overall, as Markdown for
/// `docs/testing/phase-2-benchmark.md`.
public struct BenchmarkReport: Sendable {
    /// Aggregates for a set of rows.
    public struct Summary: Hashable, Sendable {
        /// The number of meals.
        public var meals: Int
        /// The mean identity recall.
        public var identityRecall: Double?
        /// The mean identity precision.
        public var identityPrecision: Double?
        /// The mean absolute percentage calorie error.
        public var calorieError: Double?
        /// The median absolute percentage calorie error.
        public var medianCalorieError: Double?
        /// The mean absolute percentage portion error over correctly named foods.
        public var portionError: Double?
        /// The median latency in seconds.
        public var latencyP50: Double?
        /// The 90th-percentile latency in seconds.
        public var latencyP90: Double?

        init(_ rows: [BenchmarkRow]) {
            let scores = rows.map(\.score)
            let calorieErrors = scores.compactMap(\.calorieError)
            let latencies = scores.map(\.latency)
            meals = rows.count
            identityRecall = BenchmarkStatistics.mean(scores.map(\.identityRecall))
            identityPrecision = BenchmarkStatistics.mean(scores.map(\.identityPrecision))
            calorieError = BenchmarkStatistics.mean(calorieErrors)
            medianCalorieError = BenchmarkStatistics.percentile(50, of: calorieErrors)
            portionError = BenchmarkStatistics.mean(scores.compactMap(\.portionError))
            latencyP50 = BenchmarkStatistics.percentile(50, of: latencies)
            latencyP90 = BenchmarkStatistics.percentile(90, of: latencies)
        }
    }

    /// The recognizer variant, for example "v1-fm-vision".
    public var variant: String
    /// The device the run was on.
    public var device: String
    /// The scored meals.
    public var rows: [BenchmarkRow]

    /// Creates a report.
    public init(variant: String, device: String, rows: [BenchmarkRow]) {
        self.variant = variant
        self.device = device
        self.rows = rows
    }

    /// The summary of every meal.
    public var overall: Summary {
        Summary(rows)
    }

    /// The summary of each cuisine group with at least one meal.
    public var byCuisine: [(CuisineGroup, Summary)] {
        CuisineGroup.allCases.compactMap { group in
            let rows = rows.filter { $0.cuisine == group }
            return rows.isEmpty ? nil : (group, Summary(rows))
        }
    }

    /// Every calibration point in the run.
    public var calibrationPoints: [BenchmarkScore.CalibrationPoint] {
        rows.flatMap(\.score.calibrationPoints)
    }

    /// The calibration table: predicted confidence in tenths against observed accuracy.
    public var calibrationTable: [(range: ClosedRange<Double>, count: Int, accuracy: Double?)] {
        (0..<10).map { bucket in
            let low = Double(bucket) / 10
            let high = Double(bucket + 1) / 10
            let points = calibrationPoints.filter { $0.confidence >= low && ($0.confidence < high || bucket == 9) }
            let accuracy = points.isEmpty ? nil : Double(points.count(where: \.isCorrect)) / Double(points.count)
            return (low...high, points.count, accuracy)
        }
    }

    /// The report as Markdown.
    public var markdown: String {
        var lines = [
            "### \(variant) on \(device)",
            "",
            "| Group | Meals | Identity recall | Identity precision | Calorie error (mean) | Calorie error (median) "
                + "| Portion error | Latency p50 | Latency p90 |",
            "|---|---|---|---|---|---|---|---|---|",
        ]
        for (name, summary) in byCuisine.map({ ($0.0.rawValue.capitalized, $0.1) }) + [("All", overall)] {
            lines.append(
                "| \(name) | \(summary.meals) | \(Self.percent(summary.identityRecall)) "
                    + "| \(Self.percent(summary.identityPrecision)) | \(Self.percent(summary.calorieError)) "
                    + "| \(Self.percent(summary.medianCalorieError)) | \(Self.percent(summary.portionError)) "
                    + "| \(Self.seconds(summary.latencyP50)) | \(Self.seconds(summary.latencyP90)) |"
            )
        }
        if !calibrationPoints.isEmpty {
            lines += ["", "| Confidence | Items | Observed accuracy |", "|---|---|---|"]
            for row in calibrationTable where row.count > 0 {
                lines.append(
                    "| \(row.range.lowerBound.formatted(.number.precision(.fractionLength(1))))–"
                        + "\(row.range.upperBound.formatted(.number.precision(.fractionLength(1)))) "
                        + "| \(row.count) | \(Self.percent(row.accuracy)) |"
                )
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Writes `rows.json` and `report.md` into a new `<variant>-<angle>-<time>` folder in
    /// `results`, and returns the folder.
    public func write(to results: URL, angle: String) throws -> URL {
        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacing(":", with: "")
        let folder = results.appending(path: "\(variant)-\(angle)-\(stamp)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try BenchmarkLibrary.encoder.encode(rows).write(to: folder.appending(path: "rows.json"))
        try Data(markdown.utf8).write(to: folder.appending(path: "report.md"))
        return folder
    }

    private static func percent(_ value: Double?) -> String {
        value.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "–"
    }

    private static func seconds(_ value: Double?) -> String {
        value.map { "\($0.formatted(.number.precision(.fractionLength(2)))) s" } ?? "–"
    }
}
