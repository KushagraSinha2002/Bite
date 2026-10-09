import SwiftUI

/// Protein, carbohydrates and fat in grams, each with its colour bullet and its name.
///
/// Takes plain numbers so it knows nothing about meals. The names are always written out,
/// so the colours are never the only signal. At large text sizes the three stack vertically.
public struct MacroBreakdown: View {
    private let protein: Double
    private let carbohydrates: Double
    private let fat: Double

    /// Creates a breakdown from grams of each macronutrient.
    public init(protein: Double, carbohydrates: Double, fat: Double) {
        self.protein = protein
        self.carbohydrates = carbohydrates
        self.fat = fat
    }

    /// The breakdown's view hierarchy.
    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: BiteSpacing.medium) { entries }
            VStack(alignment: .leading, spacing: BiteSpacing.xSmall) { entries }
        }
    }

    @ViewBuilder private var entries: some View {
        MacroEntry(name: Text("macroProtein", bundle: .module), grams: protein, color: .macroProtein)
        MacroEntry(name: Text("macroCarbohydrates", bundle: .module), grams: carbohydrates, color: .macroCarbohydrates)
        MacroEntry(name: Text("macroFat", bundle: .module), grams: fat, color: .macroFat)
    }
}

private struct MacroEntry: View {
    let name: Text
    let grams: Double
    let color: BiteColor

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: BiteSpacing.xxSmall) {
            Circle()
                .fill(color)
                .frame(width: BiteSpacing.xSmall, height: BiteSpacing.xSmall)
                .accessibilityHidden(true)
            name
                .foregroundStyle(.biteTextSecondary)
            Text(Measurement(value: grams, unit: UnitMass.grams), format: .biteGrams)
                .monospacedDigit()
                .foregroundStyle(.biteTextPrimary)
        }
        .font(.biteCallout)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(Text(Measurement(value: grams, unit: UnitMass.grams), format: .biteGramsSpoken))
    }
}

extension FormatStyle where Self == Measurement<UnitMass>.FormatStyle {
    /// Grams for display: "12 g", "12.5 g". Whole numbers drop the decimal.
    public static var biteGrams: Self {
        .measurement(
            width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1)))
    }

    /// Grams for VoiceOver: "12.5 grams".
    public static var biteGramsSpoken: Self {
        .measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1)))
    }
}

extension FormatStyle where Self == Measurement<UnitEnergy>.FormatStyle {
    /// Kilocalories for display: "450 kcal", always whole.
    public static var biteKilocalories: Self {
        .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0)))
    }

    /// Kilocalories for VoiceOver: "450 kilocalories".
    public static var biteKilocaloriesSpoken: Self {
        .measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0)))
    }
}

#Preview("Light", traits: .sizeThatFitsLayout) {
    MacroBreakdown(protein: 24, carbohydrates: 62.5, fat: 18)
        .biteCard()
        .padding(BiteSpacing.large)
        .background(.biteBackground)
}

#Preview("Dark", traits: .sizeThatFitsLayout) {
    MacroBreakdown(protein: 24, carbohydrates: 62.5, fat: 18)
        .biteCard()
        .padding(BiteSpacing.large)
        .background(.biteBackground)
        .preferredColorScheme(.dark)
}

#Preview("AX5", traits: .sizeThatFitsLayout) {
    MacroBreakdown(protein: 24, carbohydrates: 62.5, fat: 18)
        .biteCard()
        .padding(BiteSpacing.large)
        .background(.biteBackground)
        .dynamicTypeSize(.accessibility5)
}
