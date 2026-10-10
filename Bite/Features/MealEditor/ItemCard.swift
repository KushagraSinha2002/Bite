import BiteDesignSystem
import BiteDomain
import SwiftUI

/// One item in the confirmation sheet: name, where its values came from, how sure Bite is,
/// how much, and its calories and macros (PRD CON-1, CON-2, CON-7, REC-3).
struct ItemCard: View {
    @Binding var item: MealItem
    let facts: NutritionFacts?
    let model: MealEditorModel
    let position: Int
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            HStack(alignment: .firstTextBaseline, spacing: BiteSpacing.xSmall) {
                TextField(text: $item.name, prompt: Text(.itemNamePrompt)) {
                    Text(.itemNameLabel)
                }
                .font(.biteHeadline)
                .submitLabel(.done)
                .accessibilityIdentifier("item-name-\(position)")
                ItemMenu(item: item, model: model, position: position, count: count)
            }
            if model.isNameMissing(item.id) {
                ValidationMessage(text: Text(.itemNameMissing))
            }

            let isCheckedInCloud = model.draft.recognition?.isCheckedInCloud(item.id) == true
            if !item.valueProvenances.isEmpty || item.identityConfidence != nil || item.portionConfidence != nil
                || isCheckedInCloud
            {
                ChipFlowLayout {
                    ForEach(item.valueProvenances, id: \.self) { ProvenanceBadge(provenance: $0) }
                    if let identity = item.identityConfidence {
                        ConfidenceBadge(aspect: .identity, confidence: identity)
                            .accessibilityIdentifier("item-identity-confidence-\(position)")
                    }
                    if let portion = item.portionConfidence {
                        ConfidenceBadge(aspect: .portion, confidence: portion)
                            .accessibilityIdentifier("item-portion-confidence-\(position)")
                    }
                    if isCheckedInCloud {
                        BiteBadge(Text(.recognitionCloudChecked), systemImage: "lock.icloud")
                            .accessibilityIdentifier("item-cloud-checked-\(position)")
                    }
                }
            }

            PortionRow(item: item, facts: facts, model: model, position: position)

            Divider()
            NutritionFields(item: $item)

            if let nutrition = item.nutrition, case .doesNotAddUp = NutritionCheck.check(nutrition) {
                ValidationMessage(text: Text(isPackaged ? .nutritionCheckPack : .nutritionCheckGeneral))
            }
            if item.provenance == .database {
                OpenFoodFactsCredit()
            }
        }
        .biteCard()
    }

    private var isPackaged: Bool {
        facts != nil || item.provenance == .label || item.provenance == .database
    }
}

/// Item actions: smaller or larger portions, moving and deleting.
private struct ItemMenu: View {
    let item: MealItem
    let model: MealEditorModel
    let position: Int
    let count: Int

    var body: some View {
        Menu {
            Section {
                Button {
                    model.scaleItem(item.id, by: 0.5)
                } label: {
                    Text(.itemScaleHalf)
                }
                Button {
                    model.scaleItem(item.id, by: 1.5)
                } label: {
                    Text(.itemScaleOneAndHalf)
                }
                Button {
                    model.scaleItem(item.id, by: 2)
                } label: {
                    Text(.itemScaleDouble)
                }
            }
            .disabled(item.nutrition == nil && item.portion.amount == nil)
            if count > 1 {
                Section {
                    Button {
                        withAnimation { model.moveItem(item.id, by: -1) }
                    } label: {
                        Label {
                            Text(.itemMoveUp)
                        } icon: {
                            Image(systemName: "arrow.up")
                        }
                    }
                    .disabled(position == 0)
                    Button {
                        withAnimation { model.moveItem(item.id, by: 1) }
                    } label: {
                        Label {
                            Text(.itemMoveDown)
                        } icon: {
                            Image(systemName: "arrow.down")
                        }
                    }
                    .disabled(position == count - 1)
                }
            }
            Button(role: .destructive) {
                withAnimation { model.deleteItem(item.id) }
            } label: {
                Label {
                    Text(.itemDelete)
                } icon: {
                    Image(systemName: "trash")
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.biteHeadline)
                .foregroundStyle(.biteBrandOrangeStrong)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(.itemActions))
        .accessibilityIdentifier("item-menu-\(position)")
    }
}

/// Calories and macros, each in a locale-aware field. Empty fields mean "no values yet".
private struct NutritionFields: View {
    @Binding var item: MealItem

    var body: some View {
        VStack(spacing: 0) {
            row(.calories, label: Text(.nutritionCalories), unit: NutritionFormat.kilocalorieUnit, digits: 0)
            row(.protein, label: Text(.nutritionProtein), unit: NutritionFormat.gramUnit, digits: 1)
            row(.carbohydrates, label: Text(.nutritionCarbohydrates), unit: NutritionFormat.gramUnit, digits: 1)
            row(.fat, label: Text(.nutritionFat), unit: NutritionFormat.gramUnit, digits: 1)
        }
    }

    private func row(_ field: Nutrition.Field, label: Text, unit: NumberUnit, digits: Int) -> some View {
        LabeledRow(label: label) {
            NumberField(
                label,
                prompt: .noValuePrompt,
                value: Binding {
                    item.nutrition?[field]
                } set: {
                    item.setValue($0, for: field)
                },
                unit: unit,
                range: 0...MealValidation.limit(for: field),
                fractionDigits: digits
            )
            .accessibilityIdentifier("item-\(field.rawValue)")
        }
    }
}

/// A label with its control: side by side, or stacked at accessibility text sizes.
struct LabeledRow<Content: View>: View {
    let label: Text
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: BiteSpacing.xxSmall))
            : AnyLayout(HStackLayout(spacing: BiteSpacing.small))
        layout {
            label
                .font(.biteBody)
                .foregroundStyle(.biteTextSecondary)
                .accessibilityHidden(true)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: BiteSpacing.small)
            }
            content
        }
    }
}

extension Text {
    /// The placeholder of a number field labelled beside it: a dash for "no value yet".
    static var noValuePrompt: Text { Text(verbatim: "–") }
}

/// A warning or problem under a field, with a symbol so it never relies on colour alone.
struct ValidationMessage: View {
    let text: Text

    var body: some View {
        Label {
            text
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
        }
        .font(.biteCallout)
        .foregroundStyle(.biteBrandOrangeStrong)
    }
}
