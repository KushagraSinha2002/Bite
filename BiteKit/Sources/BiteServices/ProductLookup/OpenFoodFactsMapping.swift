import BiteDomain
import Foundation

/// Turns an Open Food Facts v3 response into a ``ProductRecord``.
///
/// Records are volunteer-entered, so the mapping is defensive:
/// - numbers may arrive as strings;
/// - energy may be given in kcal, kJ or both, and sometimes one of them is wrong. When both
///   exist, the value that agrees with the macros (``NutritionCheck``) wins, kcal first;
/// - fields missing from a column are reported in ``NutritionFacts/missingFields``, never guessed.
enum OpenFoodFactsMapping {
    private struct Response: Decodable {
        struct Outcome: Decodable {
            let id: String?
        }

        let status: String?
        let result: Outcome?
        let product: Product?
    }

    private struct Product: Decodable {
        let productName: String?
        let brands: String?
        let nutriments: [String: FlexibleNumber]?
        let servingSize: String?
        let servingQuantity: FlexibleNumber?
        let servingQuantityUnit: String?
        let productQuantityUnit: String?

        enum CodingKeys: String, CodingKey {
            case productName = "product_name"
            case brands
            case nutriments
            case servingSize = "serving_size"
            case servingQuantity = "serving_quantity"
            case servingQuantityUnit = "serving_quantity_unit"
            case productQuantityUnit = "product_quantity_unit"
        }
    }

    /// A number Open Food Facts may send as a JSON number or a string. Anything else decodes as `nil`.
    private struct FlexibleNumber: Decodable {
        let value: Double?

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Double.self) {
                value = number
            } else if let text = try? container.decode(String.self) {
                value = Double(text.replacing(",", with: ".").trimmingCharacters(in: .whitespaces))
            } else {
                value = nil
            }
        }
    }

    private enum Column: String {
        case per100 = "_100g"
        case perServing = "_serving"
    }

    /// The record in `data`.
    ///
    /// Throws ``AnalysisError/productNotFound`` for a "not found" answer or a record with
    /// no name and no values, and ``AnalysisError/serviceUnavailable`` for anything unreadable.
    static func record(from data: Data, barcode: Barcode) throws(AnalysisError) -> ProductRecord {
        let response: Response
        do {
            response = try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw .serviceUnavailable
        }
        guard response.status?.hasPrefix("success") == true, let product = response.product else {
            throw response.result?.id == "product_not_found" ? .productNotFound : .serviceUnavailable
        }

        let nutriments = (product.nutriments ?? [:]).compactMapValues(\.value)
        let serving = serving(product)
        let per100 = nutrition(in: nutriments, column: .per100)
        let perServing = nutrition(
            in: nutriments, column: .perServing,
            expectedCalories: serving.amount.flatMap { amount in
                per100.map { $0.nutrition.calories * amount / 100 }
            })
        let missing = [per100, perServing].compactMap { $0?.missing }.reduce(Set<Nutrition.Field>()) { $0.union($1) }

        let isLiquid = [product.servingQuantityUnit, product.productQuantityUnit]
            .contains { $0?.lowercased() == "ml" }
        let facts = NutritionFacts(
            per100Unit: isLiquid ? .milliliter : .gram,
            per100: per100?.nutrition,
            perServing: perServing?.nutrition,
            servingAmount: serving.amount,
            servingLabel: serving.amount == nil && perServing == nil ? "" : serving.label,
            missingFields: per100 == nil && perServing == nil ? Set(Nutrition.Field.allCases) : missing
        )

        let name = capitalizedIfLowercase(tidy(product.productName ?? ""))
        let brand = product.brands?.split(separator: ",").first.map { capitalizedIfLowercase(tidy(String($0))) }
        if name.isEmpty, brand?.isEmpty ?? true, !facts.hasValues {
            throw .productNotFound
        }
        guard !name.isEmpty else {
            return ProductRecord(barcode: barcode, name: brand ?? "", facts: facts)
        }
        return ProductRecord(
            barcode: barcode, name: name, brand: brand.flatMap { mentions(name, $0) ? nil : $0 }, facts: facts)
    }

    /// The serving size: `serving_quantity`, else a weight inside `serving_size` such as
    /// "1 portion (70 g)", else a bare number in `serving_size` with `serving_quantity_unit`.
    private static func serving(_ product: Product) -> (amount: Double?, label: String) {
        let label = tidy(product.servingSize ?? "")
        if let amount = product.servingQuantity?.value, amount > 0 {
            return (amount, label)
        }
        if let match = label.firstMatch(of: /(\d+(?:[.,]\d+)?)\s*(g|ml)\b/.ignoresCase()),
            let amount = Double(match.output.1.replacing(",", with: ".")), amount > 0
        {
            return (amount, label)
        }
        if let unit = product.servingQuantityUnit?.lowercased(), ["g", "ml"].contains(unit),
            let amount = Double(label), amount > 0
        {
            return (amount, "\(label) \(unit)")
        }
        return (nil, label)
    }

    /// Whether `name` already starts with or contains the brand's first word, as in
    /// "Coca-Cola Original" from "COCA-COLA SERVICES SA/NV".
    private static func mentions(_ name: String, _ brand: String) -> Bool {
        guard let word = brand.split(whereSeparator: \.isWhitespace).first, word.count > 1 else { return false }
        return name.localizedCaseInsensitiveContains(word)
    }

    // MARK: Values

    /// The values in `column`. `expectedCalories`, from another column, picks between kcal
    /// and kJ when both are given.
    private static func nutrition(
        in nutriments: [String: Double],
        column: Column,
        expectedCalories: Double? = nil
    ) -> (nutrition: Nutrition, missing: Set<Nutrition.Field>)? {
        let suffix = column.rawValue
        let protein = nutriments["proteins" + suffix]
        let carbohydrates = nutriments["carbohydrates" + suffix]
        let fat = nutriments["fat" + suffix]
        let calories = Energy.calories(
            kcal: nutriments["energy-kcal" + suffix],
            kilojoules: nutriments["energy-kj" + suffix] ?? nutriments["energy" + suffix],
            protein: protein,
            carbohydrates: carbohydrates,
            fat: fat,
            expected: expectedCalories
        )
        let values: [Nutrition.Field: Double?] = [
            .calories: calories, .protein: protein, .carbohydrates: carbohydrates, .fat: fat,
        ]
        guard values.values.contains(where: { $0 != nil }) else { return nil }
        let nutrition = Nutrition(
            calories: calories ?? 0,
            protein: protein ?? 0,
            carbohydrates: carbohydrates ?? 0,
            fat: fat ?? 0
        )
        return (nutrition, Set(values.filter { $0.value == nil }.keys))
    }

    // MARK: Text

    private static func tidy(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// "maggi" becomes "Maggi"; names with any capital letter are left as the volunteer typed them.
    private static func capitalizedIfLowercase(_ text: String) -> String {
        guard !text.isEmpty, text == text.lowercased(), let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }
}
