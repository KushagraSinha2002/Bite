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
