import BiteDesignSystem
import BiteDomain
import SwiftUI
import UIKit

/// The foods Bite found in a photo, each with a cropped preview and a checkbox, so an
/// unrelated food can be left out (PRD REC-4). Tapping the photo adds a food Bite missed.
struct RecognitionSelectionView: View {
    let onContinue: (MealDraft) -> Void

    @State private var draft: MealDraft
    @State private var selected: Set<MealItem.ID>
    @State private var image: UIImage?

    init(draft: MealDraft, onContinue: @escaping (MealDraft) -> Void) {
        self.onContinue = onContinue
        _draft = State(initialValue: draft)
        _selected = State(initialValue: Set(draft.meal.items.map(\.id)))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BiteSpacing.medium) {
                if let photo = draft.newPhotos.first {
                    RecognitionPhoto(photo: photo, meal: draft.meal, regions: regions) { box in
                        withAnimation { addMissedItem(at: box) }
                    }
                    .accessibilityElement()
                    .accessibilityLabel(Text(.recognitionPhotoLabel))
                    .accessibilityAddTraits(.isImage)
                    .accessibilityIdentifier("selection-photo")
                }
                Text(.selectionHint)
                    .font(.biteCallout)
                    .foregroundStyle(.biteTextSecondary)
                VStack(spacing: 0) {
                    ForEach(Array(draft.meal.items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            Divider()
                        }
                        SelectionRow(item: item, crop: crop(for: item), isSelected: binding(for: item.id))
                            .accessibilityIdentifier("selection-item-\(index)")
                    }
                }
                .biteCard()
                Button {
                    withAnimation { addMissedItem(at: .around(x: 0.5, y: 0.5)) }
                } label: {
                    Label {
                        Text(.selectionAddMissed)
                    } icon: {
                        Image(systemName: "plus")
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.glass)
                .accessibilityIdentifier("selection-add-missed")
            }
            .padding(BiteSpacing.medium)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .background(.biteBackground)
        .navigationTitle(Text(.selectionTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    onContinue(draft.keeping(selected))
                } label: {
                    Text(.commonContinue)
                }
                .buttonStyle(.glassProminent)
                .tint(BiteColor.prominentFill)
                .disabled(selected.isEmpty)
                .accessibilityIdentifier("selection-continue")
            }
        }
        .task(id: draft.newPhotos.first?.id) {
            if let data = draft.newPhotos.first?.data {
                image = await Self.decode(data)
            }
        }
        .accessibilityIdentifier("recognition-selection")
    }

    /// Only selected foods are tinted, so the photo shows what will be logged.
    private var regions: [MealItem.ID: DraftRecognition.Box] {
        (draft.recognition?.regions ?? [:]).filter { selected.contains($0.key) }
    }

    private func binding(for itemID: MealItem.ID) -> Binding<Bool> {
        Binding {
            selected.contains(itemID)
        } set: { isOn in
            if isOn {
                selected.insert(itemID)
            } else {
                selected.remove(itemID)
            }
        }
    }

    private func addMissedItem(at box: DraftRecognition.Box) {
        let (updated, itemID) = draft.addingMissedItem(at: box)
        draft = updated
        selected.insert(itemID)
    }

    private func crop(for item: MealItem) -> UIImage? {
        guard let image, let cgImage = image.cgImage, let box = draft.recognition?.regions[item.id] else {
            return image
        }
        let width = Double(cgImage.width)
        let height = Double(cgImage.height)
        let rect = CGRect(x: box.x * width, y: box.y * height, width: box.width * width, height: box.height * height)
        return cgImage.cropping(to: rect.integral).map { UIImage(cgImage: $0) } ?? image
    }

    @concurrent private static func decode(_ data: Data) async -> UIImage? {
        await UIImage(data: data)?.byPreparingThumbnail(ofSize: CGSize(width: 1200, height: 1200))
    }
}

/// One found food: its crop, name and checkbox, as one toggle for VoiceOver.
private struct SelectionRow: View {
    let item: MealItem
    let crop: UIImage?
    @Binding var isSelected: Bool

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 56

    var body: some View {
        Toggle(isOn: $isSelected) {
            HStack(spacing: BiteSpacing.small) {
                ZStack {
                    Rectangle().fill(.biteSurfaceMuted)
                    if let crop {
                        Image(uiImage: crop)
                            .resizable()
                            .scaledToFill()
                    }
                }
                .frame(width: min(size, 88), height: min(size, 88))
                .clipShape(BiteRadius.shape(BiteRadius.small))
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: BiteSpacing.xxSmall) {
                    Text(item.name.isEmpty ? String(localized: .selectionNewItem) : item.name)
                        .font(.biteHeadline)
                        .foregroundStyle(.biteTextPrimary)
                    if let identity = item.identityConfidence {
                        ConfidenceBadge(aspect: .identity, confidence: identity)
                    }
                }
            }
        }
        .toggleStyle(CheckboxToggleStyle())
        .frame(minHeight: 44)
    }
}

/// A leading checkmark circle that toggles, as in Reminders.
private struct CheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: BiteSpacing.small) {
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                    .font(.biteTitle)
                    .foregroundStyle(configuration.isOn ? BiteColor.brandOrangeStrong : BiteColor.textSecondary)
                configuration.label
                Spacer(minLength: 0)
            }
            .padding(.vertical, BiteSpacing.xSmall)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? [.isToggle, .isSelected] : .isToggle)
    }
}
