import BiteDomain
import BiteServices
import Foundation

/// The recognizers the benchmark can run, by `BITE_VARIANT` name.
enum BenchmarkVariants {
    struct UnknownVariant: Error, CustomStringConvertible {
        let name: String
        var description: String {
            "Unknown BITE_VARIANT '\(name)'. Known: \(BenchmarkVariants.names.joined(separator: ", "))"
        }
    }

    static let names = ["stub"]

    static func analyzer(named name: String) throws -> any MealAnalyzing {
        switch name {
        case "stub": StubVariant()
        default: throw UnknownVariant(name: name)
        }
    }
}

/// Phase 1's behaviour, a floor for every other variant: keeps the photo, names nothing.
private struct StubVariant: MealAnalyzing {
    func analyze(_ input: MealInput) async throws(AnalysisError) -> MealDraft {
        guard case .photo(let photo, let source) = input else { throw .noFoodDetected }
        return try StubPhotoAnalyzer().draft(for: photo, source: source, now: .now)
    }
}
