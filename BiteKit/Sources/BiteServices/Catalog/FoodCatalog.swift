import BiteDomain
import Foundation

/// Bite's food catalog: the dishes recognition and description parsing can name, with values
/// from USDA FoodData Central (ADR-010).
///
/// `scripts/catalog/build_catalog.py` generates `FoodCatalog.json` from
/// `scripts/catalog/foods.json`; edit the spec and rebuild rather than editing the JSON.
public struct FoodCatalog: Sendable {
    /// How a name was matched to a food.
    public enum MatchKind: Sendable, Hashable {
        /// The name, an alias or its plural, after normalising case, accents and punctuation.
        case exact
        /// A name or alias appears as whole words inside a longer name, such as "dal" in
        /// "homemade dal with ghee". Less certain than ``exact``.
        case partial
    }

    /// A food matched to a name.
    public struct Match: Sendable, Hashable {
        /// The matched food.
        public let food: Food
        /// How it matched.
        public let kind: MatchKind
    }

    /// Every food, in catalog order.
    public let foods: [Food]
    private let byID: [String: Food]
    private let byKey: [String: Food]
    /// Keys longest first, so partial matching prefers "masala dosa" over "dosa".
    private let keysByLength: [String]

    /// Creates a catalog. When two foods share a name or alias, the first wins.
    public init(foods: [Food]) {
        self.foods = foods
        byID = Dictionary(foods.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var byKey: [String: Food] = [:]
        for food in foods {
            for key in [food.name, food.id.replacing("-", with: " ")] + food.aliases {
                let key = Self.normalized(key)
                if !key.isEmpty, byKey[key] == nil {
                    byKey[key] = food
                }
            }
        }
        self.byKey = byKey
        keysByLength = byKey.keys.sorted { ($0.count, $1) > ($1.count, $0) }
    }

    /// The catalog shipped in BiteServices.
    public static func bundled() throws -> FoodCatalog {
        guard let url = Bundle.module.url(forResource: "FoodCatalog", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return FoodCatalog(foods: try JSONDecoder().decode([Food].self, from: Data(contentsOf: url)))
    }

    /// The food with `id`.
    public func food(id: String) -> Food? {
        byID[id]
    }

    /// The foods keyed by id, as ``BenchmarkMeal/referenceNutrition(in:)`` expects.
    public var foodsByID: [String: Food] {
        byID
    }

    /// The food `name` refers to, or `nil` when the catalog doesn't know it.
    public func match(_ name: String) -> Match? {
        let key = Self.normalized(name)
        guard !key.isEmpty else { return nil }
        if let food = byKey[key] ?? byKey[Self.singular(key)] {
            return Match(food: food, kind: .exact)
        }
        let padded = " \(key) "
        let singularPadded = " \(key.split(separator: " ").map { Self.singular(String($0)) }.joined(separator: " ")) "
        for candidate in keysByLength
        where padded.contains(" \(candidate) ") || singularPadded.contains(" \(candidate) ") {
            if let food = byKey[candidate] {
                return Match(food: food, kind: .partial)
            }
        }
        return nil
    }

    /// Lowercased, without accents or punctuation, single-spaced.
    static func normalized(_ text: String) -> String {
        String(
            text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
                .lowercased()
                .map { $0.isLetter || $0.isNumber ? $0 : " " }
        )
        .split(separator: " ")
        .joined(separator: " ")
    }

    /// "rotis" to "roti", "samosas" to "samosa", "tomatoes" to "tomato".
    private static func singular(_ word: String) -> String {
        if word.hasSuffix("oes") { return String(word.dropLast(2)) }
        if word.hasSuffix("s"), !word.hasSuffix("ss"), word.count > 3 { return String(word.dropLast()) }
        return word
    }
}
