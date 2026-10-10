import BiteDomain
import Evaluations
import Foundation
import Testing

@testable import BiteServices

/// Measures description parsing (PRD CAP-3) on `Resources/descriptions.json`: typed and
/// spoken meals with the catalog foods and quantities they name. Not in `Bite.xctestplan`:
/// run `BITE_EVALUATE=descriptions scripts/evaluate.sh`.
///
/// Environment:
/// - `BITE_PARSER`: `fm` (default, as the app runs it), `fm-only` (every description to the
///   model) or `deterministic`.
/// - `BITE_EVALUATION_OUTPUT`: where to write the Evaluations result.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["BITE_EVALUATE"] == "descriptions"))
struct DescriptionParsingEvaluations {
    @Test func descriptionParsing() async throws {
        let environment = ProcessInfo.processInfo.environment
        let parserName = environment["BITE_PARSER"] ?? "fm"
        let catalog = try FoodCatalog.bundled()
        let parser: any DescriptionParsing =
            switch parserName {
            case "deterministic": DeterministicDescriptionParser()
            case "fm-only": FoundationModelsDescriptionParser(catalog: nil)
            default: FoundationModelsDescriptionParser(catalog: catalog)
            }
        let url = try #require(Bundle.module.url(forResource: "descriptions", withExtension: "json"))
        let samples = try JSONDecoder().decode([DescriptionSample].self, from: Data(contentsOf: url))
        let collected = Collector<(DescriptionSample, ParsedDescription)>()
        let evaluation = DescriptionParsingEvaluation(
            samples: samples, parser: parser, catalog: catalog, collected: collected)

        let result = try await evaluation.run(info: ["parser": parserName])

        print(DescriptionParsingEvaluation.summary(parser: parserName, results: await collected.values))

        if let output = environment["BITE_EVALUATION_OUTPUT"].map({ URL(filePath: $0) }) {
            let folder = output.appending(path: "descriptions-\(parserName)", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try result.saveJSON(to: folder)
        }
        #expect(!result.errors.hasFailures, "\(result.errors)")
    }
}

/// One description with the foods it names.
struct DescriptionSample: SampleProtocol {
    struct Item: Hashable, Sendable, Codable {
        /// The catalog food id, when the food is in the catalog.
        var food: String?
        /// The name, for foods the catalog doesn't have.
        var name: String?
        /// The quantity as said ("2 rotis", "200 g"), if any.
        var quantity: Double?
    }

    var text: String
    var items: [Item]

    var input: String { text }
    var expected: ParsedDescription? { ParsedDescription(items: items, latency: 0) }
}

/// What a parser made of a description, resolved against the catalog.
struct ParsedDescription: Hashable, Sendable, Codable {
    var items: [DescriptionSample.Item]
    var latency: TimeInterval
}

extension Metric {
    static let itemRecall = Metric("item-recall")
    static let itemPrecision = Metric("item-precision")
    static let quantityAccuracy = Metric("quantity-accuracy")
}

struct DescriptionParsingEvaluation: Evaluation {
    let samples: [DescriptionSample]
    let parser: any DescriptionParsing
    let catalog: FoodCatalog
    let collected: Collector<(DescriptionSample, ParsedDescription)>

    var dataset: ArrayLoader<DescriptionSample> {
        ArrayLoader(samples: samples)
    }

    func subject(from sample: DescriptionSample) async throws -> ModelSubject<ParsedDescription> {
        let clock = ContinuousClock()
        let start = clock.now
        let items = await parser.items(from: sample.text)
        let latency = (clock.now - start) / .seconds(1)
        let parsed = ParsedDescription(
            items: items.map { item in
                DescriptionSample.Item(
                    food: catalog.match(item.name)?.food.id, name: item.name, quantity: item.portion.amount)
            },
            latency: latency)
        await collected.append((sample, parsed))
        return ModelSubject(value: parsed)
    }

    /// A Markdown table row of the run's mean scores and median latency.
    static func summary(parser: String, results: [(DescriptionSample, ParsedDescription)]) -> String {
        let scores = results.map { score($0.0, $0.1) }
        func percent(_ values: [Double]) -> String {
            BenchmarkStatistics.mean(values).map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "–"
        }
        let latency = BenchmarkStatistics.percentile(50, of: results.map(\.1.latency)) ?? 0
        func describe(_ items: [DescriptionSample.Item]) -> String {
            items.map { "\($0.food ?? $0.name ?? "?")\($0.quantity.map { " ×\($0.formatted())" } ?? "")" }
                .joined(separator: ", ")
        }
        let misses = zip(results, scores).filter { $1.recall < 1 || $1.precision < 1 || ($1.quantityAccuracy ?? 1) < 1 }
        return """
            | Parser | Descriptions | Item recall | Item precision | Quantity accuracy | Latency p50 |
            |---|---|---|---|---|---|
            | \(parser) | \(results.count) | \(percent(scores.map(\.recall))) | \(percent(scores.map(\.precision))) \
            | \(percent(scores.compactMap(\.quantityAccuracy))) | \(latency.formatted(.number.precision(.fractionLength(2)))) s |

            | Missed description | Expected | Parsed |
            |---|---|---|

            """
                + misses.map { result, _ in
                    "| \(result.0.text) | \(describe(result.0.items)) | \(describe(result.1.items)) |"
                }.joined(separator: "\n")
    }

    var evaluators: Evaluators {
        Evaluator { (sample: DescriptionSample, subject: ModelSubject<ParsedDescription>) in
            Metric.itemRecall.scoring(Self.score(sample, subject.value).recall)
        }
        Evaluator { (sample: DescriptionSample, subject: ModelSubject<ParsedDescription>) in
            Metric.itemPrecision.scoring(Self.score(sample, subject.value).precision)
        }
        Evaluator { (sample: DescriptionSample, subject: ModelSubject<ParsedDescription>) in
            Self.score(sample, subject.value).quantityAccuracy.map { Metric.quantityAccuracy.scoring($0) }
                ?? Metric.quantityAccuracy.ignore(rationale: "No stated quantity on a matched item")
        }
        Evaluator { (_: DescriptionSample, subject: ModelSubject<ParsedDescription>) in
            Metric.latency.scoring(subject.value.latency)
        }
    }

    func aggregateMetrics(using aggregator: inout MetricsAggregator) {
        aggregator.computeMean(of: .itemRecall)
        aggregator.computeMean(of: .itemPrecision)
        aggregator.computeMean(of: .quantityAccuracy)
        aggregator.computeMedian(of: .latency)
        aggregator.custom(of: .latency, label: "p90") { BenchmarkStatistics.percentile(90, of: $0) ?? 0 }
    }

    /// Items match by catalog id, or by normalised name when either isn't in the catalog;
    /// each expected item matches once.
    static func score(
        _ sample: DescriptionSample, _ parsed: ParsedDescription
    ) -> (recall: Double, precision: Double, quantityAccuracy: Double?) {
        func key(_ item: DescriptionSample.Item) -> String {
            item.food ?? FoodCatalog.normalized(item.name ?? "")
        }
        var unmatched = parsed.items
        var matched = 0
        var quantities: [Bool] = []
        for expected in sample.items {
            guard let index = unmatched.firstIndex(where: { key($0) == key(expected) }) else { continue }
            let found = unmatched.remove(at: index)
            matched += 1
            if let quantity = expected.quantity {
                quantities.append(abs((found.quantity ?? 1) - quantity) < 0.01)
            }
        }
        return (
            sample.items.isEmpty ? 0 : Double(matched) / Double(sample.items.count),
            parsed.items.isEmpty ? 0 : Double(matched) / Double(parsed.items.count),
            quantities.isEmpty ? nil : Double(quantities.count(where: { $0 })) / Double(quantities.count)
        )
    }
}
