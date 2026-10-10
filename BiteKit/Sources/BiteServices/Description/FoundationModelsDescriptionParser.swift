import BiteDomain
import Foundation
import FoundationModels

/// Splits a meal description into items (PRD CAP-3): ``MealDescriptionParser`` when every
/// item it finds is a catalog food by exact name, otherwise the on-device Foundation Model,
/// falling back to ``MealDescriptionParser`` when the model is unavailable or fails.
///
/// The deterministic parser goes first because it's instant and, on the description
/// evaluation, more precise: the model sometimes lists containers or "no sugar" as foods.
///
/// The model returns names, quantities and units only; values come from the food catalog
/// (ADR-001, ADR-010).
public struct FoundationModelsDescriptionParser: DescriptionParsing {
    @Generable
    struct ParsedMeal {
        @Guide(description: "Each separate food or drink mentioned, in the order said", .maximumCount(12))
        var items: [ParsedItem]
    }

    @Generable
    struct ParsedItem {
        @Guide(description: "The food or drink's name only, without quantity, unit or filler words")
        var name: String
        @Guide(description: "How many units, only when the description says", .range(0.1...5000))
        var quantity: Double?
        @Guide(description: "The unit of the quantity, only when the description says")
        var unit: ParsedUnit?
    }

    /// Units ``MealDescriptionParser`` knows, so both parsers build the same portions.
    @Generable
    enum ParsedUnit: String {
        case g, kg, ml, l, cup, bowl, katori, piece, slice, glass, plate, spoon, tbsp, tsp, mug, handful, serving
    }

    static let instructions = """
        You split a person's meal description into the foods and drinks they ate, for a food \
        diary used mostly in India. Descriptions may mix Hindi and English. Keep each dish \
        whole ("masala dosa", "dal tadka"); split "with", "and" and commas into separate items. \
        Give a quantity and unit only when the person said one. Never estimate calories, \
        weights or nutrients.
        """

    private let model: SystemLanguageModel
    private let catalog: FoodCatalog?

    /// Creates a parser using `model`. Without a `catalog`, every description goes to the model.
    public init(model: SystemLanguageModel = .default, catalog: FoodCatalog?) {
        self.model = model
        self.catalog = catalog
    }

    /// The items in `description`, in the order said. Empty when nothing names a food.
    public func items(from description: String) async -> [MealItem] {
        let deterministic = MealDescriptionParser.items(from: description)
        if let catalog, !deterministic.isEmpty,
            deterministic.allSatisfy({ catalog.match($0.name)?.kind == .exact })
        {
            return deterministic
        }
        guard model.isAvailable else { return deterministic }
        let session = LanguageModelSession(model: model, instructions: Self.instructions)
        guard let parsed = try? await session.respond(to: description, generating: ParsedMeal.self).content,
            !parsed.items.isEmpty
        else { return deterministic }
        return Self.items(from: parsed)
    }

    static func items(from parsed: ParsedMeal) -> [MealItem] {
        parsed.items.enumerated().compactMap { position, item in
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            guard name.contains(where: \.isLetter), !MealDescriptionParser.isOnlyQuantity(name) else { return nil }
            return MealItem(
                position: position, name: name.prefix(1).uppercased() + name.dropFirst(),
                portion: MealDescriptionParser.portion(amount: item.quantity, unitWord: item.unit?.rawValue))
        }
    }
}

/// The Phase 1 parser as a ``DescriptionParsing``, for devices without Apple Intelligence.
public struct DeterministicDescriptionParser: DescriptionParsing {
    /// Creates the parser.
    public init() {}

    /// The items in `description`, in the order written.
    public func items(from description: String) async -> [MealItem] {
        MealDescriptionParser.items(from: description)
    }
}

/// Turns a typed or spoken meal description into items without values.
public protocol DescriptionParsing: Sendable {
    /// The items in `description`, in order. Empty when nothing names a food.
    func items(from description: String) async -> [MealItem]
}
