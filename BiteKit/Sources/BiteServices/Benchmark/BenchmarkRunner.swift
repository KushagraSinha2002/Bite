import BiteDomain
import Foundation

/// Runs ``RecognitionVariant``s over a ``BenchmarkLibrary`` on this device. Reports go to
/// `results` and the exported CLIP model is read from `models`, both inside the library root.
public struct BenchmarkRunner: BenchmarkRunning {
    struct UnknownVariant: Error, CustomStringConvertible {
        let name: String
        var description: String { "\(name) can't run in this build" }
    }

    private let library: BenchmarkLibrary
    private let allowed: [RecognitionVariant]

    /// Creates a runner over `library`. Pass `hasPrivateCloudCompute` only when the app has
    /// the Private Cloud Compute entitlement.
    public init(library: BenchmarkLibrary, hasPrivateCloudCompute: Bool) {
        self.library = library
        allowed = RecognitionVariant.allCases.filter { hasPrivateCloudCompute || !$0.needsPrivateCloudCompute }
    }

    /// The variants this build can run.
    public var variants: [String] {
        allowed.map(\.rawValue)
    }

    /// Runs `name` on every meal's `angle` photo and saves the report in `results`.
    public func run(
        variant name: String, angle: BenchmarkMeal.Angle, device: String,
        progress: @escaping @Sendable (Int, Int) -> Void
    ) async throws -> String {
        guard let variant = RecognitionVariant(rawValue: name), allowed.contains(variant) else {
            throw UnknownVariant(name: name)
        }
        let catalog = try FoodCatalog.bundled()
        let analyzer = try await variant.analyzer(
            catalog: catalog, models: library.root.appending(path: "models", directoryHint: .isDirectory))
        let photos = try library.photos(at: angle)
        var rows: [BenchmarkRow] = []
        for (meal, photo) in photos {
            try Task.checkCancellation()
            rows.append(
                try await BenchmarkRow.measure(
                    analyzer, photo: Data(contentsOf: photo), meal: meal,
                    reference: MealPrediction(reference: meal, catalog: catalog), catalog: catalog))
            progress(rows.count, photos.count)
        }
        let report = BenchmarkReport(variant: name, device: device, rows: rows)
        _ = try report.write(
            to: library.root.appending(path: "results", directoryHint: .isDirectory), angle: angle.rawValue)
        return report.markdown
    }
}
