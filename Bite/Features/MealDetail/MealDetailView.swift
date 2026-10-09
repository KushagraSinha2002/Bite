import BiteDesignSystem
import BiteDomain
import SwiftUI

/// One meal in full (``Route/meal(_:)``): photo, items with where their values came from,
/// totals, notes, tags, time and source. Edit, favourite and delete from the toolbar.
struct MealDetailView: View {
    let mealID: Meal.ID

    @Environment(\.mealStore) private var mealStore
    @Environment(\.savedMealStore) private var savedMealStore
    @State private var model: MealDetailModel?

    var body: some View {
        Group {
            if let model {
                MealDetailContent(model: model)
            } else {
                Color.clear
            }
        }
        .background(.biteBackground)
        .onAppear {
            guard model == nil else { return }
            model = MealDetailModel(mealID: mealID, mealStore: mealStore, savedMealStore: savedMealStore)
        }
    }
}

private struct MealDetailContent: View {
    let model: MealDetailModel

    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @State private var pendingDeletion: Meal?

    var body: some View {
        Group {
            switch model.state {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .loaded(let meal):
                MealDetailBody(meal: meal)
                    .toolbar { toolbar(for: meal) }
            case .deleted:
                ScrollView {
                    MascotMessage(expression: .uhOh, title: Text(.mealDeletedTitle), message: Text(.mealDeletedMessage))
                        .padding(.top, BiteSpacing.xxLarge)
                }
                .accessibilityIdentifier("meal-deleted")
            }
        }
        .navigationTitle(Text(.mealDetailTitle))
        .navigationBarTitleDisplayMode(.inline)
        .alert(Text(.mealDetailFavouriteFailed), isPresented: Bindable(model).favouriteFailed) {
            Button(role: .cancel) {
            } label: {
                Text(.commonOK)
            }
        }
        .task { await model.observe() }
        .task { await model.observeFavourite() }
        .task(id: model.state == .deleted) {
            guard model.state == .deleted else { return }
            AccessibilityNotification.Announcement(String(localized: .mealDeletedTitle)).post()
            try? await Task.sleep(for: .seconds(2))
            dismiss()
        }
        .accessibilityIdentifier("meal-detail")
    }

    @ToolbarContentBuilder private func toolbar(for meal: Meal) -> some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                Task { await model.toggleFavourite() }
            } label: {
                Label {
                    Text(model.isFavourite ? .mealDetailRemoveFavourite : .mealDetailAddFavourite)
                } icon: {
                    Image(systemName: model.isFavourite ? "star.fill" : "star")
                }
            }
            .accessibilityIdentifier("detail-favourite")
            Button(role: .destructive) {
                pendingDeletion = meal
            } label: {
                Label {
                    Text(.commonDelete)
                } icon: {
                    Image(systemName: "trash")
                }
            }
            .confirmMealDeletion($pendingDeletion) { dismiss() }
            .accessibilityIdentifier("detail-delete")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button {
                router.present(.edit(meal.id))
            } label: {
                Text(.commonEdit)
            }
            .buttonStyle(.glassProminent)
            .tint(BiteColor.prominentFill)
            .accessibilityIdentifier("detail-edit")
        }
    }
}

/// The meal's sections, top to bottom.
private struct MealDetailBody: View {
    let meal: Meal

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BiteSpacing.medium) {
                if let photo = meal.primaryPhoto {
                    MealPhotoHeader(photo: photo)
                }
                SummarySection(meal: meal)
                MealTotalsCard(meal: meal)
                if !meal.items.isEmpty {
                    ItemsSection(items: meal.items)
                }
                if !meal.notes.isEmpty || !meal.tags.isEmpty {
                    NotesSection(notes: meal.notes, tags: meal.tags)
                }
            }
            .padding(BiteSpacing.medium)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
    }
}

/// Name, time and how the meal was logged.
private struct SummarySection: View {
    let meal: Meal

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            HStack(spacing: BiteSpacing.small) {
                if meal.primaryPhoto == nil {
                    MealThumbnail(photo: nil, category: meal.category)
                }
                Text(mealName: meal)
                    .font(.biteTitle)
                    .foregroundStyle(.biteTextPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("detail-name")
            }
            Divider()
            DetailRow(label: Text(.editorTimeLabel)) {
                Text(meal.loggedAt, format: .dateTime.weekday(.wide).day().month(.wide).hour().minute())
            }
            DetailRow(label: Text(.mealDetailSourceLabel)) {
                Text(meal.source.title)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .biteCard()
    }
}

/// Each item with its portion, calories and the sources of its values.
private struct ItemsSection: View {
    let items: [MealItem]

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            Text(.editorItemsTitle)
                .font(.biteHeadline)
                .foregroundStyle(.biteTextPrimary)
                .accessibilityAddTraits(.isHeader)
            ForEach(items) { item in
                if item.id != items.first?.id {
                    Divider()
                }
                ItemSummary(item: item)
            }
            if items.contains(where: { $0.provenance == .database }) {
                OpenFoodFactsCredit()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .biteCard()
    }
}

private struct ItemSummary: View {
    let item: MealItem

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.xxSmall) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: BiteSpacing.small) {
                    name
                    Spacer(minLength: BiteSpacing.xSmall)
                    calories
                }
                VStack(alignment: .leading, spacing: BiteSpacing.xxSmall) {
                    name
                    calories
                }
            }
            if let portion = NutritionFormat.portion(item.portion) {
                Text(verbatim: portion)
                    .font(.biteCaption)
                    .foregroundStyle(.biteTextSecondary)
            }
            if !item.valueProvenances.isEmpty {
                ChipFlowLayout {
                    ForEach(item.valueProvenances, id: \.self) { ProvenanceBadge(provenance: $0) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var name: some View {
        Text(verbatim: item.name)
            .font(.biteHeadline)
            .foregroundStyle(.biteTextPrimary)
    }

    private var calories: some View {
        CaloriesText(
            calories: item.nutrition?.calories ?? 0, completeness: item.hasNutrition ? .complete : .none
        )
        .font(.biteCallout)
    }
}

/// Notes and read-only tags.
private struct NotesSection: View {
    let notes: String
    let tags: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            if !notes.isEmpty {
                heading(Text(.editorNotesLabel))
                Text(verbatim: notes)
                    .font(.biteBody)
                    .foregroundStyle(.biteTextPrimary)
            }
            if !notes.isEmpty, !tags.isEmpty {
                Divider()
            }
            if !tags.isEmpty {
                heading(Text(.mealDetailTagsTitle))
                ChipFlowLayout {
                    ForEach(tags, id: \.self) { BiteChip(Text(verbatim: $0)) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .biteCard()
    }

    private func heading(_ text: Text) -> some View {
        text
            .font(.biteHeadline)
            .foregroundStyle(.biteTextPrimary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A read-only label and value: side by side, or stacked at accessibility text sizes.
private struct DetailRow<Value: View>: View {
    let label: Text
    @ViewBuilder let value: Value

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: BiteSpacing.xxSmall))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: BiteSpacing.small))
        layout {
            label
                .foregroundStyle(.biteTextSecondary)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: BiteSpacing.small)
            }
            value
                .foregroundStyle(.biteTextPrimary)
                .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .font(.biteBody)
        .accessibilityElement(children: .combine)
    }
}

extension MealSource {
    /// How the meal was logged, for meal detail.
    var title: LocalizedStringResource {
        switch self {
        case .camera: .sourceCamera
        case .library: .sourceLibrary
        case .text: .sourceText
        case .voice: .sourceVoice
        case .barcode: .sourceBarcode
        case .label: .sourceLabel
        case .repeatMeal: .sourceRepeat
        }
    }
}

#Preview("Light", traits: .seededDependencies) {
    MealDetailPreview()
}

#Preview("Dark", traits: .seededDependencies) {
    MealDetailPreview()
        .preferredColorScheme(.dark)
}

#Preview("AX5", traits: .seededDependencies) {
    MealDetailPreview()
        .dynamicTypeSize(.accessibility5)
}

private struct MealDetailPreview: View {
    @Environment(\.mealStore) private var mealStore
    @State private var mealID: Meal.ID?

    var body: some View {
        NavigationStack {
            if let mealID {
                MealDetailView(mealID: mealID)
            }
        }
        .task {
            let interval = DateInterval(start: .distantPast, end: .distantFuture)
            mealID = try? await mealStore.meals(in: interval).last?.id
        }
    }
}
