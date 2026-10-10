import BiteDesignSystem
import BiteDomain
import SwiftUI

/// How much of an item, as one row that opens a wheel picker. Every item uses it:
/// a pack's values are recomputed from the pack, other items' values scale with the amount.
/// An estimated portion shows its weight only when Bite is sure of it (PRD REC-6).
struct PortionRow: View {
    let item: MealItem
    let facts: NutritionFacts?
    let model: MealEditorModel
    let position: Int

    @State private var isPicking = false

    private var portionText: String? { NutritionFormat.estimatedPortion(item, facts: facts) }

    var body: some View {
        Button {
            isPicking = true
        } label: {
            LabeledRow(label: Text(.portionLabel)) {
                HStack(spacing: BiteSpacing.xxSmall) {
                    Text(portionText ?? "–")
                        .font(.biteBody)
                        .foregroundStyle(portionText == nil ? BiteColor.textSecondary : BiteColor.textPrimary)
                        .multilineTextAlignment(.trailing)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.biteCaption)
                        .foregroundStyle(.biteBrandOrangeStrong)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(.portionLabel))
        .accessibilityValue(Text(portionText ?? ""))
        .accessibilityHint(Text(.portionRowHint))
        .accessibilityIdentifier("item-portion-\(position)")
        .sheet(isPresented: $isPicking) {
            PortionPickerSheet(item: item, facts: facts, model: model)
                .presentationDetents([.height(380)])
        }
    }
}

/// The wheel behind ``PortionRow``. Changes apply as the wheel turns, so the values in the
/// card update behind the sheet.
private struct PortionPickerSheet: View {
    let item: MealItem
    let facts: NutritionFacts?
    let model: MealEditorModel

    @Environment(\.dismiss) private var dismiss
    @State private var unit: Portion.Unit
    @State private var amount: Double

    init(item: MealItem, facts: NutritionFacts?, model: MealEditorModel) {
        self.item = item
        self.facts = facts
        self.model = model
        let unit = item.portion.unit
        _unit = State(initialValue: unit)
        _amount = State(initialValue: item.portion.amount ?? PortionChoices.defaultAmount(for: unit))
    }

    /// The pack's units when it can be measured both ways; otherwise just the item's.
    private var units: [Portion.Unit] {
        guard let facts, facts.nutrition(servings: 1) != nil, facts.nutrition(amount: 100) != nil else { return [] }
        return [.serving, facts.per100Unit]
    }

    private var servingSize: String {
        let label = facts?.servingLabel ?? (item.portion.unit == .serving ? item.portion.baseLabel : "")
        return NutritionFormat.portionLabel(label)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: BiteSpacing.small) {
                if !units.isEmpty {
                    Picker(selection: $unit) {
                        ForEach(units, id: \.self) { unit in
                            Text(unit.measureTitle).tag(unit)
                        }
                    } label: {
                        Text(.portionLabel)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: unit) { _, newUnit in
                        amount = newUnit == .serving ? 1 : facts?.servingAmount ?? 100
                        apply()
                    }
                }
                Picker(selection: $amount) {
                    ForEach(PortionChoices.amounts(for: unit, including: amount), id: \.self) { value in
                        Text(NutritionFormat.portion(Portion(amount: value, unit: unit)) ?? "").tag(value)
                    }
                } label: {
                    Text(.portionAmountLabel)
                }
                .pickerStyle(.wheel)
                .onChange(of: amount) { apply() }
                .accessibilityIdentifier("portion-wheel")
                if unit == .serving, !servingSize.isEmpty {
                    Text(.servingsServingIs(servingSize))
                        .font(.biteCallout)
                        .foregroundStyle(.biteTextSecondary)
                }
            }
            .padding(.horizontal, BiteSpacing.medium)
            .frame(maxHeight: .infinity, alignment: .top)
            .navigationTitle(Text(.portionLabel))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        apply()
                        dismiss()
                    } label: {
                        Text(.commonDone)
                    }
                    .accessibilityIdentifier("portion-done")
                }
            }
        }
    }

    private func apply() {
        if facts != nil {
            model.setPackagedPortion(unit == .serving ? .servings(amount) : .amount(amount), for: item.id)
        } else {
            model.setPortionAmount(amount, for: item.id)
        }
    }
}

/// The amounts the portion wheel offers.
enum PortionChoices {
    /// Quarter servings up to 20, or 5 g or mL steps up to 2 kg. An amount between
    /// steps, such as 18.8 g from a pack, is kept as its own choice.
    static func amounts(for unit: Portion.Unit, including current: Double?) -> [Double] {
        var values =
            unit == .serving
            ? stride(from: 0.25, through: 20, by: 0.25).map(\.self)
            : stride(from: 5.0, through: 2_000, by: 5).map(\.self)
        if let current, current > 0, !values.contains(current) {
            values.append(current)
            values.sort()
        }
        return values
    }

    /// Where the wheel starts for an item with no amount yet.
    static func defaultAmount(for unit: Portion.Unit) -> Double {
        unit == .serving ? 1 : 100
    }
}

extension Portion.Unit {
    /// The segment that measures a pack in this unit.
    fileprivate var measureTitle: LocalizedStringResource {
        switch self {
        case .gram: .portionUnitGrams
        case .milliliter: .portionUnitMilliliters
        case .serving: .servingsMeasureServings
        }
    }
}
