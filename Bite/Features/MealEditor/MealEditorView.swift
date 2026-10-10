import BiteDesignSystem
import BiteDomain
import SwiftUI

/// The confirmation sheet (PRD CON-1 to CON-7, REC-2 to REC-6): check and correct a meal
/// before it's saved, or edit a saved one. Create and edit differ only in the title, the button and photo removal.
///
/// Show it inside a `NavigationStack`; it adds its own title and toolbar.
struct MealEditorView: View {
    @Bindable var model: MealEditorModel
    /// Called after saving or discarding.
    let onFinish: () -> Void

    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @State private var isConfirmingDiscard = false
    @State private var isConfirmingLowConfidence = false
    @State private var saves = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BiteSpacing.medium) {
                MealHeaderSection(model: model)
                RecognitionSummarySection(model: model)
                ItemsSection(model: model)
                MealTotalsCard(meal: model.draft.meal)
                NotesAndTagsSection(meal: $model.draft.meal)
            }
            .padding(BiteSpacing.medium)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(.biteBackground)
        .navigationTitle(Text(model.mode == .create ? .editorConfirmTitle : .editorEditTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .interactiveDismissDisabled(model.hasChanges || model.isSaving)
        .confirmationDialog(
            Text(model.mode == .create ? .editorDiscardTitle : .editorDiscardChangesTitle),
            isPresented: $isConfirmingDiscard,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                discard()
            } label: {
                Text(model.mode == .create ? .editorDiscardMeal : .editorDiscardChanges)
            }
            Button(role: .cancel) {
            } label: {
                Text(.editorKeepEditing)
            }
        }
        .confirmationDialog(
            Text(.lowConfidenceTitle), isPresented: $isConfirmingLowConfidence, titleVisibility: .visible
        ) {
            Button {
                Task { await save() }
            } label: {
                Text(.lowConfidenceSave)
            }
            .accessibilityIdentifier("low-confidence-save")
            Button(role: .cancel) {
            } label: {
                Text(.lowConfidenceReview)
            }
        } message: {
            Text(.lowConfidenceMessage)
        }
        .alert(
            Text(model.saveFailure == .photo ? .editorPhotoSaveFailedTitle : .editorSaveFailedTitle),
            isPresented: Binding {
                model.saveFailure != nil
            } set: {
                if !$0 { model.saveFailure = nil }
            },
            presenting: model.saveFailure
        ) { failure in
            Button {
                Task { await save() }
            } label: {
                Text(.commonTryAgain)
            }
            if failure == .photo {
                Button {
                    Task { await save(withoutNewPhotos: true) }
                } label: {
                    Text(.editorSaveWithoutPhoto)
                }
            }
            Button(role: .cancel) {
            } label: {
                Text(.commonCancel)
            }
        } message: { failure in
            Text(failure == .photo ? .editorPhotoSaveFailedMessage : .editorSaveFailedMessage)
        }
        .sensoryFeedback(.success, trigger: saves)
        .task { await model.loadFavourite() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                Task { await model.storeForRecovery() }
            }
        }
        .accessibilityIdentifier("meal-editor")
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button {
                if model.hasChanges {
                    isConfirmingDiscard = true
                } else {
                    discard()
                }
            } label: {
                Text(model.mode == .create ? .editorDiscard : .commonCancel)
            }
            .disabled(model.isSaving)
            .accessibilityIdentifier("editor-discard")
        }
        ToolbarItem(placement: .primaryAction) {
            Button {
                model.isFavourite.toggle()
            } label: {
                Label {
                    Text(.editorFavourite)
                } icon: {
                    Image(systemName: model.isFavourite ? "star.fill" : "star")
                }
            }
            .accessibilityValue(Text(model.isFavourite ? .editorFavouriteOn : .editorFavouriteOff))
            .accessibilityIdentifier("editor-favourite")
        }
        ToolbarItem(placement: .confirmationAction) {
            Button {
                if model.needsLowConfidenceConfirmation {
                    isConfirmingLowConfidence = true
                } else {
                    Task { await save() }
                }
            } label: {
                if model.isSaving {
                    ProgressView()
                } else {
                    Text(model.mode == .create ? .commonSave : .editorSaveChanges)
                }
            }
            .buttonStyle(.glassProminent)
            .tint(BiteColor.prominentFill)
            .disabled(model.isEmpty || model.isSaving)
            .accessibilityIdentifier("editor-save")
        }
    }

    private func save(withoutNewPhotos: Bool = false) async {
        FlowSignpost.begin(.mealSave)
        let saved = await model.save(withoutNewPhotos: withoutNewPhotos)
        FlowSignpost.end(.mealSave)
        guard saved != nil else {
            if model.showsValidation, model.saveFailure == nil {
                AccessibilityNotification.Announcement(String(localized: .editorFixProblems)).post()
            }
            return
        }
        if model.mode == .create {
            preferences.firstScanCompleted = true
            router.mealLogged()
        }
        saves += 1
        onFinish()
    }

    private func discard() {
        Task {
            await model.discard()
            onFinish()
        }
    }
}

// MARK: Sections

/// The photo or category icon, the dish name and the meal time.
private struct MealHeaderSection: View {
    @Bindable var model: MealEditorModel

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            HStack(alignment: .center, spacing: BiteSpacing.small) {
                MealThumbnail(
                    photo: model.draft.meal.primaryPhoto,
                    category: model.draft.meal.category,
                    draftPhoto: model.draft.newPhotos.first
                )
                TextField(text: nameBinding, prompt: Text(.mealUnknownName)) {
                    Text(.editorNameLabel)
                }
                .font(.biteTitle)
                .submitLabel(.done)
                .accessibilityIdentifier("editor-name")
            }
            if model.mode == .edit, let photo = model.draft.meal.primaryPhoto {
                Button(role: .destructive) {
                    withAnimation { model.removePhoto(photo.id) }
                } label: {
                    Label {
                        Text(.editorRemovePhoto)
                    } icon: {
                        Image(systemName: "photo.badge.minus")
                    }
                    .frame(minHeight: 44)
                }
                .accessibilityIdentifier("editor-remove-photo")
            }
            if model.draft.meal.name?.trimmingCharacters(in: .whitespaces).isEmpty ?? true {
                Text(.editorUnknownHint)
                    .font(.biteCaption)
                    .foregroundStyle(.biteTextSecondary)
            }
            Divider()
            LabeledRow(label: Text(.editorTimeLabel)) {
                DatePicker(selection: $model.draft.meal.loggedAt, in: ...model.latestMealTime) {
                    Text(.editorTimeLabel)
                }
                .labelsHidden()
                .frame(minHeight: 44)
                .accessibilityIdentifier("editor-time")
            }
            if model.draft.isTimeFromPhoto {
                Text(.editorTimeFromPhoto)
                    .font(.biteCaption)
                    .foregroundStyle(.biteTextSecondary)
            }
        }
        .biteCard()
    }

    private var nameBinding: Binding<String> {
        Binding {
            model.draft.meal.name ?? ""
        } set: {
            model.draft.meal.name = $0
        }
    }
}

/// The items, each in its own card, and Add Item.
private struct ItemsSection: View {
    @Bindable var model: MealEditorModel

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            Text(.editorItemsTitle)
                .font(.biteHeadline)
                .foregroundStyle(.biteTextPrimary)
                .accessibilityAddTraits(.isHeader)
            let count = model.draft.meal.items.count
            ForEach(Array($model.draft.meal.items.enumerated()), id: \.element.wrappedValue.id) { index, item in
                ItemCard(
                    item: item, facts: model.draft.facts[item.wrappedValue.id], model: model, position: index,
                    count: count)
            }
            Button {
                withAnimation { _ = model.addItem() }
            } label: {
                Label {
                    Text(.editorAddItem)
                } icon: {
                    Image(systemName: "plus")
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier("editor-add-item")
        }
    }
}

/// Notes (up to 500 characters) and tags.
private struct NotesAndTagsSection: View {
    @Binding var meal: Meal

    @State private var newTag = ""

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            TextField(text: $meal.notes, prompt: Text(.editorNotesPrompt), axis: .vertical) {
                Text(.editorNotesLabel)
            }
            .font(.biteBody)
            .lineLimit(2...6)
            .onChange(of: meal.notes) { _, notes in
                if notes.count > MealValidation.maximumNotesLength {
                    meal.notes = String(notes.prefix(MealValidation.maximumNotesLength))
                }
            }
            .accessibilityIdentifier("editor-notes")
            if meal.notes.count > MealValidation.maximumNotesLength - 100 {
                Text(.editorNotesRemaining(MealValidation.maximumNotesLength - meal.notes.count))
                    .font(.biteCaption)
                    .foregroundStyle(.biteTextSecondary)
                    .monospacedDigit()
            }
            Divider()
            if !meal.tags.isEmpty {
                ChipFlowLayout {
                    ForEach(meal.tags, id: \.self) { tag in
                        BiteChip(Text(verbatim: tag), removeLabel: Text(.editorRemoveTag(tag))) {
                            withAnimation { meal.tags.removeAll { $0 == tag } }
                        }
                    }
                }
            }
            TextField(text: $newTag, prompt: Text(.editorAddTagPrompt)) {
                Text(.editorAddTagLabel)
            }
            .font(.biteBody)
            .submitLabel(.done)
            .frame(minHeight: 44)
            .onSubmit(addTag)
            .accessibilityIdentifier("editor-add-tag")
        }
        .biteCard()
    }

    private func addTag() {
        defer { newTag = "" }
        guard let tag = MealValidation.normalizedName(newTag),
            !meal.tags.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame })
        else { return }
        withAnimation { meal.tags.append(tag) }
    }
}
