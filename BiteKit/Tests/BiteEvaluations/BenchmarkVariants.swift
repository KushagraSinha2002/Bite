import BiteDomain
import BiteServices
import Foundation

/// The recognizers the benchmark can run, by `BITE_VARIANT` name.
enum BenchmarkVariants {
    struct UnknownVariant: Error, CustomStringConvertible {
        let name: String
        var description: String {
            "Unknown BITE_VARIANT '\(name)'. Known: \(RecognitionVariant.allCases.map(\.rawValue).joined(separator: ", "))"
        }
    }

    struct NeedsApp: Error, CustomStringConvertible {
        let name: String
        var description: String {
            "\(name) needs the Private Cloud Compute entitlement, which only the app has; run it from the Debug benchmark screen"
        }
    }

    /// The analyzer for `name`; `models` holds the exported CLIP model for V2 and V3.
    static func analyzer(named name: String, catalog: FoodCatalog, models: URL) async throws -> any MealAnalyzing {
        guard let variant = RecognitionVariant(rawValue: name) else { throw UnknownVariant(name: name) }
        guard !variant.needsPrivateCloudCompute else { throw NeedsApp(name: name) }
        return try await variant.analyzer(catalog: catalog, models: models)
    }
}
