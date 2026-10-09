import BiteDesignSystem
import BiteDomain
import SwiftUI

/// How much of a packaged food: servings in steps of 0.25, or grams or millilitres.
/// Values are recomputed from the pack's per-serving or per-100 figures.
struct ServingsEditor: View {
    let item: MealItem
    let facts: NutritionFacts
    let onChange: (PackagedPortion) -> Void

    private enum Measure: Hashable {
        case servings
        case amount
    }

    @State private var measure: Measure?

    private var canUseServings: Bool { facts.nutrition(servings: 1) != nil }
    private var canUseAmount: Bool { facts.nutrition(amount: 100) != nil }

    private var currentMeasure: Measure {
        measure ?? (item.portion.unit == .serving && canUseServings ? .servings : .amount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.xSmall) {
            if canUseServings && canUseAmount {
                Picker(selection: measureBinding) {
                    Text(.servingsMeasureServings).tag(Measure.servings)
                    Text(facts.per100Unit == .milliliter ? .portionUnitMilliliters : .portionUnitGrams)
                        .tag(Measure.amount)
                } label: {
                    Text(.portionLabel)
                }
                .pickerStyle(.segmented)
            }
            switch currentMeasure {
            case .servings: servings
            case .amount: amount
            }
        }
    }

    private var servings: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.xxSmall) {
            Stepper(
                value: Binding {
                    item.portion.amount ?? 1
                } set: {
                    onChange(.servings($0))
                },
                in: 0.25...50,
                step: 0.25
            ) {
                Text(NutritionFormat.servings(item.portion.amount ?? 1))
                    .font(.biteBody)
                    .monospacedDigit()
            }
            .frame(minHeight: 44)
            .accessibilityIdentifier("item-servings")
            if !facts.servingLabel.isEmpty {
                Text(.servingsServingIs(NutritionFormat.portionLabel(facts.servingLabel)))
                    .font(.biteCaption)
                    .foregroundStyle(.biteTextSecondary)
            }
        }
    }

    private var amount: some View {
        LabeledRow(label: Text(.portionAmountLabel)) {
            NumberField(
                Text(.portionAmountLabel),
                prompt: .noValuePrompt,
                value: Binding {
                    item.portion.amount
                } set: {
                    if let amount = $0, amount > 0 { onChange(.amount(amount)) }
                },
                unit: facts.per100Unit == .milliliter ? NutritionFormat.milliliterUnit : NutritionFormat.gramUnit,
                range: 0...5_000,
                fractionDigits: 0
            )
            .accessibilityIdentifier("item-amount")
        }
    }

    private var measureBinding: Binding<Measure> {
        Binding {
            currentMeasure
        } set: { newMeasure in
            measure = newMeasure
            switch newMeasure {
            case .servings: onChange(.servings(1))
            case .amount: onChange(.amount(facts.servingAmount ?? 100))
            }
        }
    }
}
