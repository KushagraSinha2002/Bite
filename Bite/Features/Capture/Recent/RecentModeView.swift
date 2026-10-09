import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Recent mode (PRD CAP-7): log a recent meal or a favourite again in one tap, at the
/// chosen portion. The copy opens for confirmation with a new time and no photo.
struct RecentModeView: View {
    @Bindable var model: CaptureViewModel

    @Environment(\.mealStore) private var mealStore
    @Environment(\.savedMealStore) private var savedMealStore
    @State private var lists: RepeatMealsModel?

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: BiteSpacing.small) {
                Picker(selection: $model.repeatList) {
                    ForEach(RepeatList.allCases) { list in
                        Text(list.title).tag(list)
                    }
                } label: {
                    Text(.repeatListPicker)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("repeat-list-picker")

                PortionPicker(selection: $model.portionMultiplier)
            }
            .padding(.horizontal, BiteSpacing.medium)
            .padding(.vertical, BiteSpacing.small)

            if let lists {
                switch model.repeatList {
                case .recent: RecentMealsList(lists: lists, onSelect: model.repeatMeal)
                case .saved: SavedMealsList(lists: lists, onSelect: model.repeatSavedMeal)
                }
            } else {
                Spacer()
            }
        }
        .task {
            if lists == nil {
                lists = RepeatMealsModel(mealStore: mealStore, savedMealStore: savedMealStore)
            }
        }
        .task(id: lists == nil) {
            await lists?.observeRecent()
        }
        .task(id: lists == nil) {
            await lists?.observeSaved()
        }
    }
}

/// ×0.5, ×1, ×1.5 or ×2 of the meal.
private struct PortionPicker: View {
    @Binding var selection: PortionMultiplier

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: BiteSpacing.small) {
            Text(.portionPickerLabel)
                .font(.biteCallout)
                .foregroundStyle(.biteTextSecondary)
                .accessibilityHidden(true)
            Picker(selection: $selection) {
                ForEach(PortionMultiplier.allCases) { multiplier in
                    let value = multiplier.value.formatted(.number.locale(locale))
                    Text(.portionMultiplier(value))
                        .accessibilityLabel(Text(.portionMultiplierSpoken(value)))
                        .tag(multiplier)
                }
            } label: {
                Text(.portionPickerLabel)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("portion-picker")
        }
    }
}

private struct RecentMealsList: View {
    let lists: RepeatMealsModel
    let onSelect: (Meal) -> Void

    var body: some View {
        if lists.hasLoadedRecent && lists.recentMeals.isEmpty {
            ScrollView {
                MascotMessage(expression: .curious, title: Text(.recentEmptyTitle), message: Text(.recentEmptyMessage))
                    .padding(.top, BiteSpacing.large)
            }
            .accessibilityIdentifier("recent-empty-state")
        } else {
            List(lists.recentMeals) { meal in
                Button {
                    onSelect(meal)
                } label: {
                    MealRow(meal: meal, showsDay: true)
                }
                .accessibilityHint(Text(.repeatMealHint))
                .listRowBackground(Rectangle().fill(.biteSurface))
            }
            .scrollContentBackground(.hidden)
            .contentMargins(.top, BiteSpacing.xSmall, for: .scrollContent)
            .accessibilityIdentifier("recent-list")
        }
    }
}

private struct SavedMealsList: View {
    let lists: RepeatMealsModel
    let onSelect: (SavedMeal) -> Void

    @State private var renaming: SavedMeal?
    @State private var newName = ""

    var body: some View {
        content
            .alert(Text(.savedMealRenameTitle), isPresented: isRenaming, presenting: renaming) { savedMeal in
                TextField(text: $newName) { Text(.savedMealNameLabel) }
                Button(role: .cancel) {
                } label: {
                    Text(.commonCancel)
                }
                Button {
                    Task { await lists.rename(savedMeal, to: newName) }
                } label: {
                    Text(.commonSave)
                }
                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .alert(Text(.savedMealActionFailed), isPresented: Bindable(lists).actionFailed) {
                Button(role: .cancel) {
                } label: {
                    Text(.commonOK)
                }
            }
    }

    @ViewBuilder private var content: some View {
        if lists.hasLoadedSaved && lists.savedMeals.isEmpty {
            ScrollView {
                MascotMessage(expression: .happy, title: Text(.savedEmptyTitle), message: Text(.savedEmptyMessage))
                    .padding(.top, BiteSpacing.large)
            }
            .accessibilityIdentifier("saved-empty-state")
        } else {
            List(lists.savedMeals) { savedMeal in
                Button {
                    onSelect(savedMeal)
                } label: {
                    SavedMealRow(savedMeal: savedMeal)
                }
                .accessibilityHint(Text(.repeatMealHint))
                .listRowBackground(Rectangle().fill(.biteSurface))
                .swipeActions {
                    deleteButton(savedMeal)
                    renameButton(savedMeal)
                }
                .contextMenu {
                    renameButton(savedMeal)
                    deleteButton(savedMeal)
                }
            }
            .scrollContentBackground(.hidden)
            .contentMargins(.top, BiteSpacing.xSmall, for: .scrollContent)
            .accessibilityIdentifier("saved-list")
        }
    }

    private var isRenaming: Binding<Bool> {
        Binding {
            renaming != nil
        } set: {
            if !$0 { renaming = nil }
        }
    }

    private func renameButton(_ savedMeal: SavedMeal) -> some View {
        Button {
            newName = savedMeal.name
            renaming = savedMeal
        } label: {
            Label {
                Text(.savedMealRename)
            } icon: {
                Image(systemName: "pencil")
            }
        }
    }

    private func deleteButton(_ savedMeal: SavedMeal) -> some View {
        Button(role: .destructive) {
            Task { await lists.delete(savedMeal) }
        } label: {
            Label {
                Text(.commonDelete)
            } icon: {
                Image(systemName: "trash")
            }
        }
    }
}

/// A favourite in the Saved list: its icon, name, items and calories.
private struct SavedMealRow: View {
    let savedMeal: SavedMeal

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: BiteSpacing.xSmall))
            : AnyLayout(HStackLayout(spacing: BiteSpacing.small))
        layout {
            MealThumbnail(photo: nil, category: savedMeal.category)
            VStack(alignment: .leading, spacing: BiteSpacing.xxSmall) {
                Text(verbatim: savedMeal.name)
                    .font(.biteHeadline)
                    .foregroundStyle(.biteTextPrimary)
                if !savedMeal.items.isEmpty {
                    Text(verbatim: savedMeal.items.map(\.name).formatted(.list(type: .and)))
                        .font(.biteCaption)
                        .foregroundStyle(.biteTextSecondary)
                        .lineLimit(2)
                }
            }
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: BiteSpacing.xSmall)
            }
            CaloriesText(calories: savedMeal.totalNutrition.calories, completeness: savedMeal.nutritionCompleteness)
                .font(.biteCallout)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
    #Preview("Recent", traits: .seededDependencies) {
        CaptureView(initialMode: .recent)
    }

    #Preview("Recent, dark", traits: .seededDependencies) {
        CaptureView(initialMode: .recent)
            .preferredColorScheme(.dark)
    }

    #Preview("Recent, AX5", traits: .seededDependencies) {
        CaptureView(initialMode: .recent)
            .dynamicTypeSize(.accessibility5)
    }
#endif
