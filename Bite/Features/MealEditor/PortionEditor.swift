import BiteDesignSystem
import BiteDomain
import SwiftUI

/// How much of a home-cooked or described item: an amount in grams, millilitres or
/// servings, and an optional natural description such as "1 katori".
///
/// Kept apart from ``ServingsEditor``: packaged foods recompute values from the pack,
/// while here the portion is a note the values don't depend on.
struct PortionEditor: View {
    @Binding var portion: Portion

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.xSmall) {
            LabeledRow(label: Text(.portionLabel)) {
                let layout =
                    dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: BiteSpacing.xxSmall))
                    : AnyLayout(HStackLayout(spacing: BiteSpacing.xSmall))
                layout {
                    NumberField(
                        Text(.portionAmountLabel),
                        prompt: .noValuePrompt,
                        value: $portion.amount,
                        unit: NutritionFormat.unit(for: portion.unit, amount: portion.amount),
                        range: 0...10_000,
                        fractionDigits: portion.unit == .serving ? 2 : 0
                    )
                    Picker(selection: $portion.unit) {
                        ForEach(Portion.Unit.allCases, id: \.self) { unit in
                            Text(unit.title).tag(unit)
                        }
                    } label: {
                        Text(.portionUnitLabel)
                    }
                    .pickerStyle(.menu)
                    .fixedSize()
                }
            }
            TextField(text: $portion.label, prompt: Text(.portionDescriptionPrompt), axis: .vertical) {
                Text(.portionDescriptionLabel)
            }
            .font(.biteBody)
            .frame(minHeight: 44)
        }
    }
}

extension Portion.Unit {
    /// The unit's name in the portion picker.
    var title: LocalizedStringResource {
        switch self {
        case .gram: .portionUnitGrams
        case .milliliter: .portionUnitMilliliters
        case .serving: .portionUnitServings
        }
    }
}
