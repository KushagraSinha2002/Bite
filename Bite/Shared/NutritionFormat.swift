import BiteDesignSystem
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

    /// Millilitres in a ``NumberField``, read as "200 millilitres".
    static let milliliterUnit = NumberUnit(symbol: Text(.unitMilliliters)) { value in
        Text(
            Measurement(value: value, unit: UnitVolume.milliliters),
            format: .measurement(
                width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1)))
        )
    }
}
