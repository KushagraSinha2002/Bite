import BiteDomain
import CoreGraphics
import Foundation
import FoundationModels

/// Reads a meal photo with a vision-capable Foundation Model (ADR-009 V1, and the Private
/// Cloud Compute upper bound with ``PrivateCloudComputeLanguageModel``).
///
/// The model only names foods from the catalog, counts pieces and names containers. It never
/// gives nutrition numbers; those come from the catalog (ADR-001, ADR-010).
public struct FoundationModelsPlateReader: PhotoRecognizing {
    /// How sure the model says it is, mapped to a raw identity score.
    static let certainty: [String: Double] = ["certain": 0.9, "likely": 0.7, "unsure": 0.4]
    static let otherFood = "Something else"
    /// Pixels on the longest edge sent to the model; more costs latency without helping names.
    public static let maxPixelSize = 1024

    private let model: any LanguageModel
    private let recognizer: RecognizedFood.Recognizer
    private let catalog: FoodCatalog
    private let schema: GenerationSchema

    /// Creates a reader using `model`, naming foods from `catalog`. With `namesAndCountsOnly`,
    /// the model isn't asked for containers or sizes, so other portions are typical servings.
    public init(
        model: any LanguageModel, recognizer: RecognizedFood.Recognizer, catalog: FoodCatalog,
        namesAndCountsOnly: Bool = false
    ) throws {
        self.model = model
        self.recognizer = recognizer
        self.catalog = catalog
        schema = try Self.schema(names: catalog.foods.map(\.name), namesAndCountsOnly: namesAndCountsOnly)
    }

    /// Whether `model` can read images at all right now.
    public static func canRead(with model: any LanguageModel) -> Bool {
        model.capabilities.contains(.vision) && model.capabilities.contains(.guidedGeneration)
    }

    /// The catalog foods the model names in `image`.
    public func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] {
        do {
            return try await read(image)
        } catch {
            throw Self.analysisError(for: error)
        }
    }

    /// The catalog foods the model names in `image`, throwing the model's own errors, such
    /// as Private Cloud Compute's daily limit.
    func read(_ image: CGImage) async throws -> [RecognizedFood] {
        let session = LanguageModelSession(model: model, instructions: Self.instructions)
        let content = try await session.respond(schema: schema) {
            "List each separate food or drink in this photo."
            Attachment(image).label("meal")
        }.content
        return Self.foods(in: content, catalog: catalog, recognizer: recognizer)
    }

    /// Prepares the model so the first photo after the camera opens is faster.
    public func prewarm() {
        LanguageModelSession(model: model, instructions: Self.instructions).prewarm()
    }

    static let instructions = """
        You identify foods and drinks in meal photos for a food diary used mostly in India.
        Name each distinct item once, choosing the closest dish from the allowed names. Use \
        "\(otherFood)" only when nothing is close, and then describe it in otherName. Count \
        pieces of breads, idlis, dosas, eggs, slices and similar. Name the container each item \
        is served in when you can see it. Say how sure you are. Never estimate calories, \
        weights or nutrients.
        """

    static func schema(names: [String], namesAndCountsOnly: Bool = false) throws -> GenerationSchema {
        let portions: [DynamicGenerationSchema.Property] = [
            .init(
                name: "container", description: "What it is served in",
                schema: DynamicGenerationSchema(name: "Container", anyOf: PortionEstimator.containers),
                isOptional: true),
            .init(
                name: "size", description: "The serving size compared with a usual one",
                schema: DynamicGenerationSchema(name: "Size", anyOf: PortionEstimator.Size.allCases.map(\.rawValue)),
                isOptional: true),
        ]
        let item = DynamicGenerationSchema(
            name: "PlateItem",
            properties: [
                .init(
                    name: "name", description: "The closest allowed dish name",
                    schema: DynamicGenerationSchema(name: "FoodName", anyOf: names + [otherFood])),
                .init(
                    name: "otherName", description: "What it is, only when name is \(otherFood)",
                    schema: DynamicGenerationSchema(type: String.self), isOptional: true),
                .init(
                    name: "count", description: "Number of pieces, for counted foods",
                    schema: DynamicGenerationSchema(type: Int.self, guides: [.range(1...20)]), isOptional: true),
            ] + (namesAndCountsOnly ? [] : portions) + [
                .init(
                    name: "certainty", description: "How sure you are about the name",
                    schema: DynamicGenerationSchema(name: "Certainty", anyOf: Array(certainty.keys.sorted())))
            ]
        )
        let plate = DynamicGenerationSchema(
            name: "Plate",
            properties: [
                .init(
                    name: "items",
                    schema: DynamicGenerationSchema(arrayOf: item, minimumElements: 0, maximumElements: 8))
            ]
        )
        return try GenerationSchema(root: plate, dependencies: [])
    }

    static func foods(
        in content: GeneratedContent, catalog: FoodCatalog, recognizer: RecognizedFood.Recognizer
    ) -> [RecognizedFood] {
        let items = (try? content.value([GeneratedContent].self, forProperty: "items")) ?? []
        var seen: Set<String> = []
        return items.compactMap { item in
            guard let name = try? item.value(String.self, forProperty: "name") else { return nil }
            let spoken = name == otherFood ? (try? item.value(String?.self, forProperty: "otherName")) ?? nil : name
            guard let spoken, let match = catalog.match(spoken), seen.insert(match.food.id).inserted else { return nil }
            let certainty = (try? item.value(String.self, forProperty: "certainty")).flatMap { Self.certainty[$0] }
            let portion = PortionEstimator.estimate(
                food: match.food,
                count: (try? item.value(Int?.self, forProperty: "count")) ?? nil,
                container: (try? item.value(String?.self, forProperty: "container")) ?? nil,
                size: ((try? item.value(String?.self, forProperty: "size")) ?? nil).flatMap(PortionEstimator.Size.init)
            )
            let score = (certainty ?? 0.4) * (match.kind == .exact ? 1 : 0.8)
            return RecognizedFood(
                food: match.food, servings: portion.servings, serving: portion.serving, portionSource: portion.source,
                identityScore: score, recognizer: recognizer)
        }
    }

    static func analysisError(for error: any Error) -> AnalysisError {
        if error is CancellationError { return .cancelled }
        switch error as? LanguageModelError {
        case .guardrailViolation, .refusal, .unsupportedLanguageOrLocale: return .noFoodDetected
        default: break
        }
        if case .networkFailure = error as? PrivateCloudComputeLanguageModel.Error { return .offline }
        return .serviceUnavailable
    }
}
