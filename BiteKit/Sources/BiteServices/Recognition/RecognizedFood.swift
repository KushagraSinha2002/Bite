import BiteDomain
import CoreGraphics
import Foundation

/// Names the foods in a photo. Each Phase 2 variant (ADR-009) is one of these.
public protocol PhotoRecognizing: Sendable {
    /// The catalog foods in `image`, most prominent first. Empty when no food is recognised.
    func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood]
    /// Gets ready for a photo, so recognising it is faster.
    func prewarm()
}

extension PhotoRecognizing {
    /// Does nothing: most recognizers have nothing to prepare.
    public func prewarm() {}
}

/// A catalog food recognised in a photo, with a portion in natural servings.
///
/// Scores are raw recognizer outputs, 0 to 1; ``ConfidenceCalibrator`` maps them to
/// calibrated confidence.
public struct RecognizedFood: Hashable, Sendable {
    /// Where the portion came from, most to least reliable.
    public enum PortionSource: String, Hashable, Sendable, Codable, CodingKeyRepresentable {
        /// Measured from LiDAR depth.
        case depth
        /// A count of pieces, such as 2 rotis.
        case count
        /// A recognised container, such as a katori or a glass.
        case container
        /// The food's typical serving.
        case typical
    }

    /// Who named the food.
    public enum Recognizer: String, Hashable, Sendable, Codable, CodingKeyRepresentable {
        /// Apple's on-device Foundation Model.
        case onDeviceModel
        /// Apple's Private Cloud Compute model, after the user opted in.
        case privateCloudCompute
        /// The on-device Core AI CLIP classifier.
        case clip
        /// Google Gemini, through Bite's Edge Function.
        case gemini
    }

    /// The catalog food.
    public var food: Food
    /// How many of ``serving`` were eaten.
    public var servings: Double
    /// The serving ``servings`` counts, from the food's servings.
    public var serving: Food.Serving
    /// Where the portion came from.
    public var portionSource: PortionSource
    /// How sure the recognizer is about the food, 0 to 1, uncalibrated.
    public var identityScore: Double
    /// Who named the food.
    public var recognizer: Recognizer
    /// Where the food is in the photo, when a classifier placed it.
    public var region: DraftRecognition.Box?
    /// Whether ``food`` is from Bite's catalog. Ad-hoc Gemini foods are not.
    public var isCatalogFood: Bool

    /// Creates a recognised food.
    public init(
        food: Food,
        servings: Double,
        serving: Food.Serving,
        portionSource: PortionSource,
        identityScore: Double,
        recognizer: Recognizer,
        region: DraftRecognition.Box? = nil,
        isCatalogFood: Bool = true
    ) {
        self.food = food
        self.servings = servings
        self.serving = serving
        self.portionSource = portionSource
        self.identityScore = min(max(identityScore, 0), 1)
        self.recognizer = recognizer
        self.region = region
        self.isCatalogFood = isCatalogFood
    }

    /// The amount eaten in the food's ``Food/per100Unit``.
    public var amount: Double {
        servings * serving.amount
    }
}

/// Turns what a recognizer saw (a count, a container, a size) into servings of a catalog food.
public enum PortionEstimator {
    /// A relative size a recognizer can report.
    public enum Size: String, Sendable, CaseIterable {
        case small, medium, large

        var factor: Double {
            switch self {
            case .small: 0.7
            case .medium: 1
            case .large: 1.4
            }
        }
    }

    /// Containers people serve food in, as recognizers name them.
    public static let containers = ["katori", "bowl", "plate", "cup", "glass", "mug", "tumbler", "slice", "piece"]

    /// The portion of `food`: `count` pieces for counted foods, else one `container` of a
    /// matching serving scaled by `size`, else one typical serving.
    public static func estimate(
        food: Food, count: Int?, container: String?, size: Size?
    ) -> (servings: Double, serving: Food.Serving, source: RecognizedFood.PortionSource) {
        let factor = size?.factor ?? 1
        if food.isCounted, let count, count > 0 {
            return (Double(count), food.typicalServing, .count)
        }
        if let container = container?.lowercased(),
            let serving = food.servings.first(where: { $0.label.lowercased().contains(container) })
        {
            return (factor, serving, .container)
        }
        return (factor, food.typicalServing, .typical)
    }
}

extension MealItem {
    /// A draft item for a recognised food: catalog values for its portion, raw scores as
    /// confidence until calibrated, and estimate provenance.
    init(recognized: RecognizedFood, position: Int, identity: Confidence, portion: Confidence) {
        let nutrition = recognized.food.nutrition(amount: recognized.amount)
        self.init(
            position: position,
            name: recognized.food.name,
            portion: .servings(recognized.servings, each: recognized.serving.label),
            nutrition: nutrition,
            estimatedNutrition: nutrition,
            identityConfidence: identity,
            portionConfidence: portion,
            provenance: recognized.isCatalogFood ? .estimate : .modelEstimate
        )
    }
}
