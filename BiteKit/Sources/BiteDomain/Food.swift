import Foundation

/// The launch cuisine groups the benchmark and the food catalog are organised by (PRD REC-9).
public enum CuisineGroup: String, Sendable, Codable, CaseIterable {
    case indian
    case continental
    case salad
    case coffee
}

/// A dish or drink in Bite's food catalog, with composition values from a cited source.
///
/// Recognition and description parsing only name foods; the numbers always come from a
/// catalog entry (ADR-001, ADR-010).
public struct Food: Identifiable, Hashable, Sendable, Codable {
    /// A typical serving, for example "1 katori" of 150 g.
    public struct Serving: Hashable, Sendable, Codable {
        /// What one serving is called, for example "1 katori" or "1 roti".
        public var label: String
        /// Its size in ``Food/per100Unit``.
        public var amount: Double

        /// Creates a serving.
        public init(label: String, amount: Double) {
            self.label = label
            self.amount = amount
        }
    }

    /// A stable identifier such as `dal-tadka`.
    public let id: String
    /// The display name, for example "Dal tadka".
    public var name: String
    /// Other names people use, including Hindi and Hinglish ones, lowercased.
    public var aliases: [String]
    /// The cuisine group.
    public var group: CuisineGroup
    /// Whether ``per100`` is per 100 g or per 100 ml.
    public var per100Unit: Portion.Unit
    /// Values per 100 g or 100 ml.
    public var per100: Nutrition
    /// Typical servings, the most common first. Never empty for catalog entries.
    public var servings: [Serving]
    /// Whether people count it in pieces (rotis, idlis, eggs), so a count is the portion.
    public var isCounted: Bool
    /// Grams per millilitre, used to turn a measured volume into weight.
    public var density: Double
    /// Where the values come from, for example "USDA FDC SR Legacy 168878".
    public var source: String

    /// Creates a food.
    public init(
        id: String,
        name: String,
        aliases: [String] = [],
        group: CuisineGroup,
        per100Unit: Portion.Unit = .gram,
        per100: Nutrition,
        servings: [Serving],
        isCounted: Bool = false,
        density: Double = 1,
        source: String
    ) {
        self.id = id
        self.name = name
        self.aliases = aliases
        self.group = group
        self.per100Unit = per100Unit == .milliliter ? .milliliter : .gram
        self.per100 = per100
        self.servings = servings
        self.isCounted = isCounted
        self.density = density
        self.source = source
    }

    /// The most common serving, or 100 g/ml when none is listed.
    public var typicalServing: Serving {
        servings.first ?? Serving(label: per100Unit == .milliliter ? "100 ml" : "100 g", amount: 100)
    }

    /// The food as nutrition facts with its typical serving, so the editor can rescale it.
    public var facts: NutritionFacts {
        NutritionFacts(
            per100Unit: per100Unit,
            per100: per100,
            servingAmount: typicalServing.amount,
            servingLabel: typicalServing.label
        )
    }

    /// The amount of `servings` typical servings in ``per100Unit``.
    public func amount(servings: Double) -> Double {
        typicalServing.amount * servings
    }

    /// The amount in ``per100Unit`` that weighs `grams`.
    public func amount(grams: Double) -> Double {
        per100Unit == .milliliter ? grams / max(density, 0.01) : grams
    }

    /// The nutrition of `amount` in ``per100Unit``.
    public func nutrition(amount: Double) -> Nutrition {
        per100.scaled(by: amount / 100)
    }
}
