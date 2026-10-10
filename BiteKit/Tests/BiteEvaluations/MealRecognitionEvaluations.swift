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
/// - `BITE_MODELS_DIR`: the exported CLIP model for V2 and V3. Default `<BITE_BENCHMARK_DIR>/models`.
@Suite(.enabled(if: BenchmarkEnvironment.directory != nil, "Set BITE_BENCHMARK_DIR to run the benchmark"))
struct MealRecognitionEvaluations {
    @Test func photoRecognition() async throws {
        let environment = try #require(BenchmarkEnvironment.current)
        let catalog = try FoodCatalog.bundled()
        let samples = try environment.samples(catalog: catalog)
        try #require(!samples.isEmpty, "No meals with a \(environment.angle) photo in \(environment.directory.path())")
        let rows = Collector<BenchmarkRow>()
        let analyzer = try await BenchmarkVariants.analyzer(
            named: environment.variant, catalog: catalog, models: environment.models)
        let evaluation = MealRecognitionEvaluation(samples: samples, analyzer: analyzer, catalog: catalog, rows: rows)

        let result = try await evaluation.run(info: ["variant": environment.variant, "angle": environment.angle])

        let report = BenchmarkReport(variant: environment.variant, device: environment.device, rows: await rows.values)
        try environment.write(result: result, report: report)
        print(report.markdown)
        #expect(!result.errors.hasFailures, "\(result.errors)")
    }
}

/// The benchmark run's settings, from the environment.
struct BenchmarkEnvironment {
    struct UnknownAngle: Error, CustomStringConvertible {
        let name: String
        var description: String { "Unknown BITE_ANGLE '\(name)'. Known: top, angled" }
    }

    let directory: URL
    let variant: String
    let angle: String
    let output: URL
    let models: URL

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
                ?? directory.appending(path: "results", directoryHint: .isDirectory),
            models: environment["BITE_MODELS_DIR"].map { URL(filePath: $0) }
                ?? directory.appending(path: "models", directoryHint: .isDirectory)
        )
    }

    var device: String {
        ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"].map { "Simulator (\($0))" }
            ?? ProcessInfo.processInfo.hostName
    }

    /// Every benchmark meal that has a photo at ``angle``, with its weighed truth.
    func samples(catalog: FoodCatalog) throws -> [BenchmarkSample] {
        guard let angle = BenchmarkMeal.Angle(rawValue: angle) else { throw UnknownAngle(name: angle) }
        return try BenchmarkLibrary(root: directory).photos(at: angle).map { meal, photo in
            BenchmarkSample(
                meal: meal, photoPath: photo.path(percentEncoded: false),
                reference: MealPrediction(reference: meal, catalog: catalog))
        }
    }

    /// Writes the Evaluations result JSON, the scored rows and the Markdown report.
    func write(result: EvaluationResult, report: BenchmarkReport) throws {
        try result.saveJSON(to: report.write(to: output, angle: angle))
    }
}
