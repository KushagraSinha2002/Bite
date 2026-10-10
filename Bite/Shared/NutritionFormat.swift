import BiteDesignSystem
import BiteDomain
import Foundation
import SwiftUI

/// The one place nutrition numbers become text. Views never build these strings themselves.
enum NutritionFormat {
    /// "450 kcal".
    static func calories(_ kilocalories: Double, locale: Locale = .autoupdatingCurrent) -> String {
        Measurement(value: kilocalories, unit: UnitEnergy.kilocalories).formatted(.biteKilocalories.locale(locale))
    }

    /// "450 kilocalories", for VoiceOver.
    static func caloriesSpoken(_ kilocalories: Double, locale: Locale = .autoupdatingCurrent) -> String {
        Measurement(value: kilocalories, unit: UnitEnergy.kilocalories).formatted(
            .biteKilocaloriesSpoken.locale(locale))
    }

    /// "12.5 g".
    static func grams(_ grams: Double, locale: Locale = .autoupdatingCurrent) -> String {
        Measurement(value: grams, unit: UnitMass.grams).formatted(.biteGrams.locale(locale))
    }

    /// Calories in a ``NumberField``: whole numbers, read as "450 kilocalories".
    static let kilocalorieUnit = NumberUnit(symbol: Text(.unitKilocalories)) { value in
        Text(Measurement(value: value, unit: UnitEnergy.kilocalories), format: .biteKilocaloriesSpoken)
    }

    /// Grams in a ``NumberField``, read as "12.5 grams".
    static let gramUnit = NumberUnit(symbol: Text(.unitGrams)) { value in
        Text(Measurement(value: value, unit: UnitMass.grams), format: .biteGramsSpoken)
    }

    /// Servings in a ``NumberField``: "serving" for exactly one, "servings" otherwise.
    static func servingUnit(for amount: Double?) -> NumberUnit {
        NumberUnit(symbol: Text(amount == 1 ? .unitServing : .unitServings)) { value in
            Text(servings(value))
        }
    }

    /// "1.5 servings".
    static func servings(_ servings: Double, locale: Locale = .autoupdatingCurrent) -> LocalizedStringResource {
        let number = servings.formatted(.number.precision(.fractionLength(0...2)).locale(locale))
        return servings == 1 ? .servingCountOne(number) : .servingCountOther(number)
    }

    /// The portion: "150 g", "200 mL", "1.5 servings", "1 serving (20 g)",
    /// "1 serving (1 tsp, 20 g)" or "2.25 servings (20 g each)"; just the description when
    /// there is no amount, and `nil` when nothing is known.
    static func portion(_ portion: Portion, locale: Locale = .autoupdatingCurrent) -> String? {
        let label = portionLabel(portion.baseLabel)
        guard let amount = portion.amount else { return label.isEmpty ? nil : label }
        if portion.unit == .serving, !label.isEmpty {
            let label = label.replacing(/\s*\(([^()]+)\)$/) { ", \($0.output.1)" }
            let count = String(localized: servings(amount, locale: locale))
            let text: LocalizedStringResource =
                amount == 1 ? .portionServingOneWithSize(count, label) : .portionServingsWithSizeEach(count, label)
            return String(localized: text)
        }
        switch portion.unit {
        case .gram:
            return grams(amount, locale: locale)
        case .milliliter:
            return Measurement(value: amount, unit: UnitVolume.milliliters).formatted(
                .measurement(
                    width: .abbreviated, usage: .asProvided,
                    numberFormatStyle: .number.precision(.fractionLength(0...1))
                )
                .locale(locale))
        case .serving:
            return String(localized: servings(amount, locale: locale))
        }
    }

    /// An item's portion, following PRD REC-6 for estimates: with its weight when Bite is
    /// sure of the portion, "About …" when it isn't. Other portions are as ``portion(_:locale:)``.
    static func estimatedPortion(
        _ item: MealItem, facts: NutritionFacts?, locale: Locale = .autoupdatingCurrent
    ) -> String? {
        guard let text = portion(item.portion, locale: locale) else { return nil }
        guard item.provenance == .estimate, let confidence = item.portionConfidence else { return text }
        guard confidence.level == .high else { return String(localized: .portionAbout(text)) }
        guard item.portion.unit == .serving, let servings = item.portion.amount, let facts,
            let servingAmount = facts.servingAmount,
            let weight = portion(
                Portion(amount: (servings * servingAmount / 5).rounded() * 5, unit: facts.per100Unit), locale: locale)
        else { return text }
        return String(localized: .portionWithWeight(text, weight))
    }

    /// A portion description as printed on a pack, with metric units written one way and
    /// spaced from the number ("20g" and "200 ML" read "20 g" and "200 mL"), and a generic
    /// "1 portion (70 g)" or "Per serve (18.8 g)" reduced to its size, "70 g".
    static func portionLabel(_ label: String) -> String {
        let label =
            label
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacing(/(\d)\s*((?i:kg|mg|g|ml|l))\b/) { "\($0.output.1) \(metricUnit($0.output.2))" }
        if let generic = label.wholeMatch(
            of: /(?i:1|one|per)\s+(?i:portion|serving|serve)s?\s*\((.+)\)/)
        {
            return String(generic.output.1)
        }
        return label
    }

    private static func metricUnit(_ unit: Substring) -> String {
        switch unit.lowercased() {
        case "ml": "mL"
        case "l": "L"
        default: unit.lowercased()
        }
    }

    /// The ``NumberField`` unit for a portion unit.
    static func unit(for portionUnit: Portion.Unit, amount: Double?) -> NumberUnit {
        switch portionUnit {
        case .gram: gramUnit
        case .milliliter: milliliterUnit
        case .serving: servingUnit(for: amount)
        }
    }

    /// Millilitres in a ``NumberField``, read as "200 millilitres".
    static let milliliterUnit = NumberUnit(symbol: Text(.unitMilliliters)) { value in
        Text(
            Measurement(value: value, unit: UnitVolume.milliliters),
            format: .measurement(
                width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1)))
        )
    }
}
