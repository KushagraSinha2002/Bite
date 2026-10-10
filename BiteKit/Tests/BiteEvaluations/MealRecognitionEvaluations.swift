import BiteDomain
import BiteServices
import Evaluations
import Foundation
import Testing

/// Runs the Phase 2 benchmark. Not in `Bite.xctestplan`: run `scripts/evaluate.sh`.
///
/// Environment (`scripts/evaluate.sh` passes these through):
/// - `BITE_BENCHMARK_DIR`: the benchmark folder exported from the Debug benchmark screen.
/// - `BITE_VARIANT`: which recognizer to run (see ``BenchmarkVariants``). Default `stub`.
/// - `BITE_ANGLE`: `top` or `angled`. Default `top`.
/// - `BITE_EVALUATION_OUTPUT`: where to write results. Default `<BITE_BENCHMARK_DIR>/results`.
@Suite(.enabled(if: BenchmarkEnvironment.directory != nil, "Set BITE_BENCHMARK_DIR to run the benchmark"))
struct MealRecognitionEvaluations {
    @Test func photoRecognition() async throws {
        let environment = try #require(BenchmarkEnvironment.current)
        let catalog = try FoodCatalog.bundled()
        let samples = try environment.samples(catalog: catalog)
        try #require(!samples.isEmpty, "No meals with a \(environment.angle) photo in \(environment.directory.path())")
        let rows = RowCollector()
        let evaluation = MealRecognitionEvaluation(
            samples: samples, analyzer: try BenchmarkVariants.analyzer(named: environment.variant), catalog: catalog,
            rows: rows)

        let result = try await evaluation.run(info: ["variant": environment.variant, "angle": environment.angle])

        let report = BenchmarkReport(variant: environment.variant, device: environment.device, rows: await rows.rows)
        try environment.write(result: result, report: report)
        print(report.markdown)
        #expect(!result.errors.hasFailures, "\(result.errors)")
    }
}

/// The benchmark run's settings, from the environment.
struct BenchmarkEnvironment {
    let directory: URL
    let variant: String
    let angle: String
    let output: URL

    static var directory: URL? {
        ProcessInfo.processInfo.environment["BITE_BENCHMARK_DIR"].flatMap { $0.isEmpty ? nil : URL(filePath: $0) }
    }

    static var current: BenchmarkEnvironment? {
        guard let directory else { return nil }
        let environment = ProcessInfo.processInfo.environment
        return BenchmarkEnvironment(
            directory: directory,
            variant: environment["BITE_VARIANT"] ?? "stub",
            angle: environment["BITE_ANGLE"] ?? BenchmarkMeal.Angle.top.rawValue,
            output: environment["BITE_EVALUATION_OUTPUT"].map { URL(filePath: $0) }
                ?? directory.appending(path: "results", directoryHint: .isDirectory)
        )
    }

    var device: String {
        ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"].map { "Simulator (\($0))" }
            ?? ProcessInfo.processInfo.hostName
    }

    /// Every benchmark meal that has a photo at ``angle``, with its weighed truth.
    func samples(catalog: FoodCatalog) throws -> [BenchmarkSample] {
        try BenchmarkLibrary(root: directory).mealFolders().compactMap { meal, folder in
            guard let photo = meal.photos.first(where: { $0.angle.rawValue == angle }) else { return nil }
            return BenchmarkSample(
                meal: meal, photoPath: folder.appending(path: photo.file).path(percentEncoded: false),
                reference: MealPrediction(reference: meal, catalog: catalog))
        }
    }

    /// Writes the Evaluations result JSON, the scored rows and the Markdown report.
    func write(result: EvaluationResult, report: BenchmarkReport) throws {
        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacing(":", with: "")
        let folder = output.appending(path: "\(variant)-\(angle)-\(stamp)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try result.saveJSON(to: folder)
        try BenchmarkLibrary.encoder.encode(report.rows).write(to: folder.appending(path: "rows.json"))
        try Data(report.markdown.utf8).write(to: folder.appending(path: "report.md"))
    }
}
