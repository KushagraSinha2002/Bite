import BiteDomain
import Foundation

/// Maps raw recognizer scores to calibrated confidence with Platt scaling,
/// `p = 1 / (1 + exp(a * score + b))`, fitted on the weighed-meal benchmark.
///
/// Until a fit exists for a recognizer, scores pass through unchanged.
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

    /// Identity curves by recognizer.
    public var identity: [RecognizedFood.Recognizer: Curve]
    /// Portion confidence by portion source, before any fit: depth and counts are reliable,
    /// containers less so, typical servings least (PRD REC-6).
    public var portion: [RecognizedFood.PortionSource: Double]

    /// Creates a calibrator.
    public init(
        identity: [RecognizedFood.Recognizer: Curve] = [:],
        portion: [RecognizedFood.PortionSource: Double] = [.depth: 0.85, .count: 0.8, .container: 0.55, .typical: 0.35]
    ) {
        self.identity = identity
        self.portion = portion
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
