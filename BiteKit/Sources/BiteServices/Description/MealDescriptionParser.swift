import BiteDomain
import Foundation

/// Splits a typed or spoken meal description into items, deterministically (PRD CAP-3).
///
/// "2 dosa with sambar and chutney" becomes three items: 2 × dosa, sambar and chutney.
/// Items get quantities, never nutrition values; Phase 2 replaces this with on-device
/// language understanding behind the same analyzer.
///
/// - Separators: "with", "and", "&", "plus", commas, "+", semicolons and new lines.
/// - Quantities: digits ("2", "1.5"), fractions ("1/2", "1 1/2"), number words ("two",
///   "a", "half") and an attached unit ("200g"), leading or trailing ("gulab jamun 2").
/// - Units: g, kg, ml, l, and natural units (cup, bowl, katori, piece, slice, glass, plate,
///   spoon, tbsp, tsp, serving).
/// - Fillers: leading "the", "some", "um", "I had" and similar are dropped, as are items of
///   only fillers.
public enum MealDescriptionParser {
    private enum Unit {
        case gram(multiplier: Double)
        case milliliter(multiplier: Double)
        /// A count of something, labelled by one of it: "two slices" is 2 × "1 slice".
        case natural(singular: String)
    }

    private static let numberWords: [String: Double] = [
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7,
        "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "half": 0.5, "quarter": 0.25,
        "couple": 2, "dozen": 12,
    ]

    private static let units: [String: Unit] = {
        var units: [String: Unit] = [
            "g": .gram(multiplier: 1), "gm": .gram(multiplier: 1), "gms": .gram(multiplier: 1),
            "gram": .gram(multiplier: 1), "grams": .gram(multiplier: 1), "kg": .gram(multiplier: 1000),
            "ml": .milliliter(multiplier: 1), "l": .milliliter(multiplier: 1000),
            "litre": .milliliter(multiplier: 1000), "litres": .milliliter(multiplier: 1000),
            "liter": .milliliter(multiplier: 1000), "liters": .milliliter(multiplier: 1000),
        ]
        let natural: [String: [String]] = [
            "cup": ["cup", "cups"], "bowl": ["bowl", "bowls"], "katori": ["katori", "katoris"],
            "piece": ["piece", "pieces", "pc", "pcs"], "slice": ["slice", "slices"], "glass": ["glass", "glasses"],
            "plate": ["plate", "plates"], "spoon": ["spoon", "spoons"], "tbsp": ["tbsp"], "tsp": ["tsp"],
            "serving": ["serving", "servings"], "mug": ["mug", "mugs"], "handful": ["handful", "handfuls"],
        ]
        for (singular, words) in natural {
            for word in words {
                units[word] = .natural(singular: singular)
            }
        }
        return units
    }()

    /// The items in `description`, in the order written. Empty when nothing names a food.
    public static func items(from description: String) -> [MealItem] {
        description
            .lowercased()
            .split(separator: /\s+(?:with|and|&|plus)\s+|[,+;\n]/)
            .compactMap { item(from: String($0)) }
            .enumerated()
            .map { index, item in
                var item = item
                item.position = index
                return item
            }
    }

    /// Words people say before a food that aren't part of its name, mostly when speaking:
    /// "the dal and um rice", "two rotis, and the".
    private static let fillers: Set<String> = [
        "the", "some", "um", "umm", "uh", "also", "then", "and", "so", "i", "we", "had", "ate", "just",
    ]

    private static func item(from part: String) -> MealItem? {
        var words = part.split(whereSeparator: \.isWhitespace).map(String.init)
        while let first = words.first, fillers.contains(first.trimmingCharacters(in: .punctuationCharacters)) {
            words.removeFirst()
        }
        guard !words.isEmpty else { return nil }

        var quantityWords: [String] = []
        var amount: Double?
        if let (value, used) = quantity(in: words) {
            amount = value
            quantityWords = Array(words.prefix(used))
            words.removeFirst(used)
        }
        if amount == 0.5, words.first == "a" || words.first == "an" {
            quantityWords.append(words.removeFirst())
        }
        if amount == nil, words.count > 1, let last = words.last, let trailing = number(last) {
            amount = trailing
            quantityWords = [words.removeLast()]
        }

        var unit: Unit?
        if let first = words.first, let match = units[first] {
            unit = match
            quantityWords.append(words.removeFirst())
        } else if let attached = quantityWords.last?.wholeMatch(of: /(\d+(?:\.\d+)?)([a-z]+)/),
            let match = units[String(attached.output.2)]
        {
            unit = match
        }
        if words.first == "of" {
            words.removeFirst()
        }

        let name = words.joined(separator: " ").trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        guard !name.isEmpty, name.contains(where: \.isLetter) else { return nil }
        return MealItem(
            name: name.prefix(1).uppercased() + name.dropFirst(), portion: portion(amount, unit))
    }

    /// A leading quantity and how many words it used.
    private static func quantity(in words: [String]) -> (Double, Int)? {
        guard let first = words.first else { return nil }
        if words.count > 1, let whole = Double(first), let fraction = fraction(words[1]) {
            return (whole + fraction, 2)
        }
        if let value = number(first) {
            return (value, 1)
        }
        if let value = numberWords[first] {
            return (value, 1)
        }
        return nil
    }

    /// "2", "1.5", "1/2" or "200g" (the number part).
    private static func number(_ word: String) -> Double? {
        if let value = fraction(word) ?? Double(word) {
            return value
        }
        guard let attached = word.wholeMatch(of: /(\d+(?:\.\d+)?)([a-z]+)/), units[String(attached.output.2)] != nil
        else { return nil }
        return Double(attached.output.1)
    }

    private static func fraction(_ word: String) -> Double? {
        guard let match = word.wholeMatch(of: /(\d+)\/(\d+)/),
            let numerator = Double(match.output.1), let denominator = Double(match.output.2), denominator > 0
        else { return nil }
        return numerator / denominator
    }

    /// Whether `name` is only quantities, sizes and units ("Bowl", "half plate"), not a food.
    static func isOnlyQuantity(_ name: String) -> Bool {
        let sizes: Set<String> = ["big", "small", "large", "medium", "full", "extra"]
        return name.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).allSatisfy { word in
            let word = String(word)
            return units[word] != nil || numberWords[word] != nil || sizes.contains(word) || fillers.contains(word)
                || number(word) != nil
        }
    }

    /// The portion for `amount` of `unitWord`, a unit as written ("g", "katoris", "slice").
    static func portion(amount: Double?, unitWord: String?) -> Portion {
        portion(amount, unitWord.flatMap { units[$0.lowercased()] })
    }

    private static func portion(_ amount: Double?, _ unit: Unit?) -> Portion {
        switch unit {
        case .gram(let multiplier):
            return Portion(amount: (amount ?? 1) * multiplier, unit: .gram)
        case .milliliter(let multiplier):
            return Portion(amount: (amount ?? 1) * multiplier, unit: .milliliter)
        case .natural(let singular):
            return Portion(amount: amount ?? 1, unit: .serving, label: singular == "serving" ? "" : "1 \(singular)")
        case nil:
            return amount.map { Portion(amount: $0, unit: .serving) } ?? Portion()
        }
    }
}
