import BiteDomain
import Foundation

/// Reads nutrition facts from the text rows of a label. Pure, so it is tested without Vision.
///
/// Each row is one line of the label, with its table cells in reading order. The parser
/// handles:
/// - per-100 g/ml, per-serving and %RDA columns, in any order;
/// - "kJ / kcal" written together, or energy on two rows;
/// - decimal commas and common OCR slips in numbers (O for 0, l or I for 1);
/// - bilingual labels: non-Latin text is ignored;
/// - "Serving size 30 g", including US labels that are per serving;
/// - sub-rows such as sugars and saturated fat, which are ignored.
///
/// Fields it can't find are reported in ``NutritionFacts/missingFields``, never guessed.
public enum NutritionLabelParser {
    enum Column: Hashable {
        case per100
        case perServing
        case dailyValue
    }

    private enum Row: Equatable {
        case energy
        case field(Nutrition.Field)
    }

    private enum EnergyUnit {
        case kcal
        case kilojoules
    }

    struct Number {
        let value: Double
        let unit: String
    }

    /// The facts on the label, or `nil` when no nutrition values were found.
    public static func parse(_ rows: [String]) -> NutritionFacts? {
        let lines = rows.map(clean).filter { !$0.isEmpty }
        let wholeText = lines.joined(separator: "\n")
        let header = header(in: lines)
        let columns = header?.columns ?? defaultColumns(for: wholeText)
        let valueColumns = columns.filter { $0 != .dailyValue }

        var kcal: [Column: Double] = [:]
        var kilojoules: [Column: Double] = [:]
        var fields: [Column: [Nutrition.Field: Double]] = [:]
        for line in lines {
            let (label, numbers) = tokenize(line)
            guard let row = row(forLabel: label) else { continue }
            switch row {
            case .energy:
                for (unit, column, value) in energyValues(numbers, label: label, columns: columns) {
                    switch unit {
                    case .kcal: kcal[column] = kcal[column] ?? value
                    case .kilojoules: kilojoules[column] = kilojoules[column] ?? value
                    }
                }
            case .field(let field):
                for (column, value) in assign(numbers.filter { $0.unit != "%" }.map(\.value), to: columns)
                where fields[column]?[field] == nil {
                    fields[column, default: [:]][field] = value
                }
            }
        }

        var per100: Nutrition?
        var perServing: Nutrition?
        var missing: Set<Nutrition.Field> = []
        for column in valueColumns {
            let macros = fields[column] ?? [:]
            let calories = Energy.calories(
                kcal: kcal[column],
                kilojoules: kilojoules[column],
                protein: macros[.protein],
                carbohydrates: macros[.carbohydrates],
                fat: macros[.fat]
            )
            guard calories != nil || !macros.isEmpty else { continue }
            var values = macros
            values[.calories] = calories
            missing.formUnion(Nutrition.Field.allCases.filter { values[$0] == nil })
            let nutrition = Nutrition(
                calories: calories ?? 0,
                protein: macros[.protein] ?? 0,
                carbohydrates: macros[.carbohydrates] ?? 0,
                fat: macros[.fat] ?? 0
            )
            if column == .per100 {
                per100 = nutrition
            } else {
                perServing = nutrition
            }
        }
        guard per100 != nil || perServing != nil else { return nil }

        let serving = servingSize(in: lines) ?? header?.serving
        if let serving, let first = per100, let second = perServing,
            looksSwapped(per100: first, perServing: second, servingAmount: serving.amount)
        {
            (per100, perServing) = (second, first)
        }
        return NutritionFacts(
            per100Unit: wholeText.contains(/100\s*ml/) ? .milliliter : .gram,
            per100: per100,
            perServing: perServing,
            servingAmount: serving?.amount,
            servingLabel: serving?.label ?? "",
            missingFields: missing
        )
    }

    // MARK: Cleaning

    /// Lowercased Latin text with OCR slips in numbers fixed and decimal commas as points.
    static func clean(_ row: String) -> String {
        let latin = String(
            String.UnicodeScalarView(
                row.unicodeScalars.map { $0.isASCII || $0 == "µ" ? $0 : " " }
            )
        )
        let tokens = latin.lowercased().split(whereSeparator: \.isWhitespace).map { fixNumberToken(String($0)) }
        return
            tokens
            .joined(separator: " ")
            .replacing(/(\d),(\d{3})(?!\d)(?=\s*(kj|kcal))/) { "\($0.output.1)\($0.output.2)" }
            .replacing(/(\d),(\d)/) { "\($0.output.1).\($0.output.2)" }
    }

    /// "1O.5g" becomes "10.5g" and "l2" becomes "12"; words are left alone. "og" alone is "0g".
    private static func fixNumberToken(_ token: String) -> String {
        if token == "og" || token == "o" {
            return token == "og" ? "0g" : token
        }
        guard token.contains(where: \.isNumber),
            token.wholeMatch(of: /[\doil|.,]+(g|mg|ml|kcal|kj|%)?\)?/) != nil
        else { return token }
        var fixed = ""
        var reachedUnit = false
        for character in token {
            if !reachedUnit, character.isLetter, !"oil".contains(character) {
                reachedUnit = true
            }
            if reachedUnit {
                fixed.append(character)
                continue
            }
            switch character {
            case "o": fixed.append("0")
            case "i", "l", "|": fixed.append("1")
            default: fixed.append(character)
            }
        }
        return fixed
    }

    // MARK: Columns

    /// The column header. A photo taken at an angle can split it over several lines, such as
    /// "per serve (70 g) %rda" above "nutrients per 100 g", so every header line above the
    /// first value row counts. Split headers lose their left-to-right order: their value
    /// columns are taken as per 100 then per serving, which ``looksSwapped`` checks.
    private static func header(in lines: [String]) -> (
        columns: [Column], serving: (amount: Double, label: String)?
    )? {
        let aboveValues = lines.prefix { line in
            let (label, numbers) = tokenize(line)
            return row(forLabel: label) == nil || numbers.isEmpty
        }
        let headers = aboveValues.compactMap(columns(inHeader:))
        guard headers.count > 1 else { return headers.first ?? lines.lazy.compactMap(columns(inHeader:)).first }
        let found = Set(headers.flatMap(\.columns))
        let columns = [Column.per100, .perServing, .dailyValue].filter(found.contains)
        return (columns, headers.lazy.compactMap(\.serving).first)
    }

    /// Whether the per-serving values look like the per-100 ones and the other way round:
    /// a serving of `servingAmount` should hold `servingAmount / 100` of the per-100 energy.
    private static func looksSwapped(per100: Nutrition, perServing: Nutrition, servingAmount: Double) -> Bool {
        guard per100.calories > 0, perServing.calories > 0, servingAmount > 0, servingAmount != 100 else {
            return false
        }
        let expected = servingAmount / 100
        func near(_ ratio: Double) -> Bool { abs(ratio - expected) <= expected * 0.15 }
        return !near(perServing.calories / per100.calories) && near(per100.calories / perServing.calories)
    }

    private static func columns(inHeader line: String) -> (
        columns: [Column], serving: (amount: Double, label: String)?
    )? {
        guard row(forLabel: tokenize(line).label) == nil, !line.contains(/serv(ing|e)\s*size|servings?\s*per/) else {
            return nil
        }
        var found: [(index: String.Index, column: Column)] = []
        var serving: (amount: Double, label: String)?

        for match in line.matches(of: /(per\s*)?100\s*(g|ml)\b/) {
            found.append((match.range.lowerBound, .per100))
        }
        for match in line.matches(of: /per\s*serv(ing|e)|serving|per\s*(\d+(?:\.\d+)?)\s*(g|ml)\b/) {
            if let amount = match.output.2.flatMap({ Double($0) }) {
                guard amount != 100 else { continue }
                serving = (amount, "\(match.output.2 ?? "") \(match.output.3 ?? "g")")
            }
            found.append((match.range.lowerBound, .perServing))
        }
        for match in line.matches(of: /%\s*\(?(rda|gda|dv|ri)|\brda\b|\bgda\b|daily value|reference intake/) {
            found.append((match.range.lowerBound, .dailyValue))
        }
        if serving == nil, let match = line.firstMatch(of: /serv(?:ing|e)[^\d]*\((\d+(?:\.\d+)?)\s*(g|ml)\)/) {
            serving = (Double(match.output.1) ?? 0, "\(match.output.1) \(match.output.2)")
        }

        var columns: [Column] = []
        for entry in found.sorted(by: { $0.index < $1.index }) where !columns.contains(entry.column) {
            columns.append(entry.column)
        }
        guard columns.contains(where: { $0 != .dailyValue }) else { return nil }
        return (columns, serving)
    }

    private static func defaultColumns(for text: String) -> [Column] {
        let perServingOnly =
            text.contains("nutrition facts") || text.contains("amount per serving")
            || (text.contains(/per\s*serv/) && !text.contains(/100\s*(g|ml)/))
        return perServingOnly ? [.perServing, .dailyValue] : [.per100, .dailyValue]
    }

    /// Pairs values with value columns in order. A row with one value per column, including
    /// %RDA columns written without a percent sign, is matched position by position.
    private static func assign(_ values: [Double], to columns: [Column]) -> [(Column, Double)] {
        let targets = values.count >= columns.count ? columns : columns.filter { $0 != .dailyValue }
        return zip(targets, values).filter { $0.0 != .dailyValue }
    }

    // MARK: Rows

    private static func row(forLabel label: String) -> Row? {
        if label.contains(
            /saturat|trans|mono|poly|unsaturat|sugar|fib(re|er)|sodium|salt|cholesterol|from fat|per pack|per container|servings/
        ) {
            return nil
        }
        if label.contains(/energy|calories|\bkcal\b|\bkj\b/) {
            return .energy
        }
        if label.contains("protein") {
            return .field(.protein)
        }
        if label.contains(/carbohydrate|\bcarbs?\b/) {
            return .field(.carbohydrates)
        }
        if label.contains(/\bfats?\b|\blipids?\b/) {
            return .field(.fat)
        }
        return nil
    }

    /// Splits a row into its words and its numbers. A unit written apart from its number
    /// ("454 kcal") joins it; a word that merely starts with a digit ("3uf", a misread
    /// Devanagari word) stays a word.
    static func tokenize(_ line: String) -> (label: String, numbers: [Number]) {
        let units: Set<String> = ["kcal", "kj", "cal", "mg", "g", "ml", "%"]
        var words: [String] = []
        var numbers: [Number] = []
        var previousWasBareNumber = false
        for raw in line.split(whereSeparator: { $0.isWhitespace || $0 == "/" || $0 == "|" }) {
            let token = raw.trimmingCharacters(in: CharacterSet(charactersIn: "()[]{}:;,*"))
            if let match = token.wholeMatch(of: /(\d+(?:\.\d+)?)(kcal|kj|cal|mg|g|ml|%)?/),
                let value = Double(match.output.1)
            {
                let unit = String(match.output.2 ?? "")
                numbers.append(Number(value: value, unit: unit))
                previousWasBareNumber = unit.isEmpty
            } else if previousWasBareNumber, units.contains(token), let last = numbers.popLast() {
                numbers.append(Number(value: last.value, unit: token))
                previousWasBareNumber = false
            } else {
                words.append(token)
                previousWasBareNumber = false
            }
        }
        return (words.joined(separator: " "), numbers)
    }

    /// Energy values per column and unit. Unitless numbers take their unit from the row
    /// label: "Energy (kJ/kcal) 1894/448" alternates in the label's order.
    private static func energyValues(
        _ numbers: [Number],
        label: String,
        columns: [Column]
    ) -> [(EnergyUnit, Column, Double)] {
        let explicit = numbers.filter { ["kcal", "cal", "kj"].contains($0.unit) }
        if !explicit.isEmpty {
            let kcalValues = explicit.filter { $0.unit != "kj" }.map(\.value)
            let kilojouleValues = explicit.filter { $0.unit == "kj" }.map(\.value)
            return assign(kcalValues, to: columns).map { (.kcal, $0.0, $0.1) }
                + assign(kilojouleValues, to: columns).map { (.kilojoules, $0.0, $0.1) }
        }

        let values = numbers.filter { $0.unit.isEmpty }.map(\.value)
        let kilojouleIndex = label.firstRange(of: "kj")?.lowerBound
        let kcalIndex = label.firstRange(of: /kcal|calories/)?.lowerBound
        switch (kilojouleIndex, kcalIndex) {
        case (let kilojoules?, let kcal?):
            let order: [EnergyUnit] = kilojoules < kcal ? [.kilojoules, .kcal] : [.kcal, .kilojoules]
            let pairs = stride(from: 0, to: values.count - 1, by: 2).map { (values[$0], values[$0 + 1]) }
            let firsts = assign(pairs.map(\.0), to: columns).map { (order[0], $0.0, $0.1) }
            let seconds = assign(pairs.map(\.1), to: columns).map { (order[1], $0.0, $0.1) }
            return firsts + seconds
        case (.some, nil):
            return assign(values, to: columns).map { (.kilojoules, $0.0, $0.1) }
        default:
            return assign(values, to: columns).map { (.kcal, $0.0, $0.1) }
        }
    }

    // MARK: Serving size

    private static func servingSize(in lines: [String]) -> (amount: Double, label: String)? {
        for line in lines {
            guard let size = line.firstMatch(of: /serv(?:ing|e)\s*size\s*:?\s*(.*)/) else { continue }
            let rest = String(size.output.1).trimmingCharacters(in: .whitespaces)
            guard let amount = rest.firstMatch(of: /(\d+(?:\.\d+)?)\s*(g|ml)\b/), let value = Double(amount.output.1)
            else { continue }
            return (value, rest)
        }
        return nil
    }
}
