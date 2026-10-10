import BiteDomain
import Foundation

/// Maps raw recognizer scores to calibrated confidence with Platt scaling,
/// `p = 1 / (1 + exp(a * score + b))`, fitted on the weighed-meal benchmark.
///
/// Until a fit exists for a recognizer, scores pass through unchanged. The app uses
/// ``bundled()``, which `scripts/fit_calibration.py` writes from a benchmark run's `rows.json`;
/// benchmark runs use an empty calibrator, so their rows hold raw scores to fit.
public struct ConfidenceCalibrator: Sendable, Codable, Hashable {
    /// One fitted curve.
    public struct Curve: Sendable, Codable, Hashable {
        /// The slope; negative so higher scores mean higher confidence.
        public var a: Double
        /// The offset.
        public var b: Double

        /// Creates a curve.
        public init(a: Double, b: Double) {
            self.a = a
            self.b = b
        }

        /// The calibrated probability for `score`.
        public func probability(for score: Double) -> Double {
            1 / (1 + exp(a * score + b))
        }
    }

    /// Increases with every refit, so a report can say which curves it used.
    public var version: Int
    /// The benchmark run the curves were fitted on, or `nil` before the first fit.
    public var fittedOn: String?
    /// Identity curves by recognizer.
    public var identity: [RecognizedFood.Recognizer: Curve]
    /// Portion confidence by portion source, before any fit: depth and counts are reliable,
    /// containers less so, typical servings least (PRD REC-6).
    public var portion: [RecognizedFood.PortionSource: Double]

    /// Creates a calibrator.
    public init(
        version: Int = 0,
        fittedOn: String? = nil,
        identity: [RecognizedFood.Recognizer: Curve] = [:],
        portion: [RecognizedFood.PortionSource: Double] = [.depth: 0.85, .count: 0.8, .container: 0.55, .typical: 0.35]
    ) {
        self.version = version
        self.fittedOn = fittedOn
        self.identity = identity
        self.portion = portion
    }

    /// The curves in `ConfidenceCalibration.json`.
    public static func bundled() throws -> ConfidenceCalibrator {
        guard let url = Bundle.module.url(forResource: "ConfidenceCalibration", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(ConfidenceCalibrator.self, from: Data(contentsOf: url))
    }

    /// The calibrated identity confidence of `food`.
    public func identityConfidence(of food: RecognizedFood) -> Confidence {
        Confidence(identity[food.recognizer]?.probability(for: food.identityScore) ?? food.identityScore)
    }

    /// The portion confidence of `food`.
    public func portionConfidence(of food: RecognizedFood) -> Confidence {
        Confidence(portion[food.portionSource] ?? 0.35)
    }
}
