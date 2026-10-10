import BiteDesignSystem
import BiteDomain
import SwiftUI
import UIKit

/// The meal photo with each recognised food softly tinted by confidence (PRD REC-2). The
/// tint is blurred, so it never suggests pixel-level precision.
struct RecognitionPhoto: View {
    let photo: DraftPhoto
    let meal: Meal
    let regions: [MealItem.ID: DraftRecognition.Box]
    /// Called with a region around the point the user tapped, for a food recognition missed.
    var onTap: ((DraftRecognition.Box) -> Void)?

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .overlay { tints }
                    .overlay { tapTarget }
            } else {
                Rectangle().fill(.biteSurfaceMuted).aspectRatio(4 / 3, contentMode: .fit)
            }
        }
        .clipShape(BiteRadius.shape(BiteRadius.medium))
        .task(id: photo.id) {
            image = await Self.decode(photo.data)
        }
    }

    private var tints: some View {
        GeometryReader { proxy in
            ForEach(meal.items) { item in
                if let box = regions[item.id] {
                    let size = CGSize(width: box.width * proxy.size.width, height: box.height * proxy.size.height)
                    RoundedRectangle(cornerRadius: min(size.width, size.height) / 3)
                        .fill(item.confidenceTint.opacity(0.45))
                        .frame(width: size.width, height: size.height)
                        .position(
                            x: (box.x + box.width / 2) * proxy.size.width,
                            y: (box.y + box.height / 2) * proxy.size.height)
                }
            }
            .blur(radius: 14)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var tapTarget: some View {
        if let onTap {
            GeometryReader { proxy in
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        onTap(
                            .around(x: location.x / proxy.size.width, y: location.y / proxy.size.height))
                    }
            }
        }
    }

    @concurrent private static func decode(_ data: Data) async -> UIImage? {
        await UIImage(data: data)?.byPreparingThumbnail(ofSize: CGSize(width: 1200, height: 1200))
    }
}

/// The recognised photo, what Bite is least sure about, and another angle when it could
/// help (PRD REC-2, REC-5). Only for new meals from a photo.
struct RecognitionSummarySection: View {
    let model: MealEditorModel

    @State private var isTakingAngle = false

    var body: some View {
        if model.mode == .create, let recognition = model.draft.recognition,
            let photo = model.draft.newPhotos.first(where: { $0.role == .primary })
        {
            VStack(alignment: .leading, spacing: BiteSpacing.small) {
                RecognitionPhoto(photo: photo, meal: model.draft.meal, regions: recognition.regions)
                    .accessibilityElement()
                    .accessibilityLabel(Text(.recognitionPhotoLabel))
                    .accessibilityAddTraits(.isImage)
                model.draft.meal.leastCertainText
                    .font(.biteBody)
                    .foregroundStyle(.biteTextPrimary)
                    .accessibilityIdentifier("recognition-summary")
                if recognition.cloudCheck == .limitReached {
                    Text(.recognitionCloudLimit)
                        .font(.biteCaption)
                        .foregroundStyle(.biteTextSecondary)
                        .accessibilityIdentifier("recognition-cloud-limit")
                }
                if recognition.suggestsAnotherAngle {
                    Text(.recognitionAnotherAngleHint)
                        .font(.biteCaption)
                        .foregroundStyle(.biteTextSecondary)
                    Button {
                        isTakingAngle = true
                    } label: {
                        Label {
                            Text(.recognitionAnotherAngle)
                        } icon: {
                            Image(systemName: "camera.rotate")
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    .accessibilityIdentifier("recognition-another-angle")
                }
            }
            .biteCard()
            .fullScreenCover(isPresented: $isTakingAngle) {
                AnotherAngleView { angle, use in
                    withAnimation { model.applyAngle(angle, use: use) }
                }
            }
        }
    }
}

/// How sure Bite is about what an item is and how much there is (PRD REC-3).
struct ConfidenceBadge: View {
    let aspect: Meal.ConfidenceAspect
    let confidence: Confidence

    var body: some View {
        BiteBadge(Text(title), systemImage: symbol)
    }

    private var title: LocalizedStringResource {
        switch (aspect, confidence.level) {
        case (.identity, .high): .confidenceIdentityHigh
        case (.identity, .medium): .confidenceIdentityMedium
        case (.identity, .low): .confidenceIdentityLow
        case (.portion, .high): .confidencePortionHigh
        case (.portion, .medium): .confidencePortionMedium
        case (.portion, .low): .confidencePortionLow
        }
    }

    private var symbol: String {
        switch confidence.level {
        case .high: "checkmark.circle"
        case .medium: "circle.lefthalf.filled"
        case .low: "questionmark.circle"
        }
    }
}

/// A camera for another angle of the meal; after the shot, the user chooses whether it
/// replaces the estimate or merges with it (PRD REC-5).
private struct AnotherAngleView: View {
    let onUse: (MealDraft, DraftRecognition.AngleUse) -> Void

    @Environment(\.cameraFactory) private var cameraFactory
    @Environment(\.mealAnalyzer) private var analyzer
    @Environment(\.dismiss) private var dismiss
    @State private var camera: (any CameraControlling)?
    @State private var angle: MealDraft?
    @State private var isAnalyzing = false
    @State private var failed = false

    var body: some View {
        NavigationStack {
            ZStack {
                if let camera {
                    CameraPreview(camera: camera).ignoresSafeArea()
                }
                VStack(spacing: BiteSpacing.medium) {
                    Spacer()
                    if isAnalyzing {
                        ProgressView {
                            Text(.recognitionAngleAnalyzing)
                        }
                        .padding(BiteSpacing.medium)
                        .glassEffect()
                    } else if failed {
                        Text(.recognitionAngleFailed)
                            .font(.biteBody)
                            .padding(BiteSpacing.medium)
                            .glassEffect()
                            .accessibilityIdentifier("angle-failed")
                    }
                    ShutterButton(action: takePhoto)
                        .disabled(isAnalyzing)
                        .padding(.bottom, BiteSpacing.large)
                }
                .padding(.horizontal, BiteSpacing.medium)
            }
            .navigationTitle(Text(.recognitionAngleTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text(.commonCancel)
                    }
                    .accessibilityIdentifier("angle-cancel")
                }
            }
            .confirmationDialog(
                Text(.recognitionAngleUseTitle),
                isPresented: Binding {
                    angle != nil
                } set: {
                    if !$0 { angle = nil }
                },
                titleVisibility: .visible,
                presenting: angle
            ) { angle in
                Button {
                    onUse(angle, .merge)
                    dismiss()
                } label: {
                    Text(.recognitionAngleMerge)
                }
                .accessibilityIdentifier("angle-merge")
                Button {
                    onUse(angle, .replace)
                    dismiss()
                } label: {
                    Text(.recognitionAngleReplace)
                }
                .accessibilityIdentifier("angle-replace")
                Button(role: .cancel) {
                } label: {
                    Text(.commonCancel)
                }
            }
        }
        .task {
            let camera = cameraFactory.make()
            self.camera = camera
            if camera.access == .notDetermined {
                await camera.requestAccess()
            }
            await camera.setPrefersDepth(true)
            await camera.start()
        }
        .onDisappear {
            let camera = camera
            Task { await camera?.stop() }
        }
    }

    private func takePhoto() {
        guard let camera, !isAnalyzing else { return }
        failed = false
        isAnalyzing = true
        Task {
            defer { isAnalyzing = false }
            do {
                let data = try await camera.capturePhoto()
                angle = try await analyzer.analyze(.photo(DraftPhoto(data: data, role: .additional), source: .camera))
            } catch {
                failed = true
            }
        }
    }
}

extension Meal {
    /// "I'm least sure how much rice there is", or that Bite is sure about everything (REC-2).
    var leastCertainText: Text {
        guard let (item, aspect) = leastCertain else { return Text(.recognitionAllSure) }
        let name = item.name.trimmingCharacters(in: .whitespaces).localizedLowercase
        guard !name.isEmpty else { return Text(.recognitionLeastSureUnnamed) }
        return Text(aspect == .identity ? .recognitionLeastSureIdentity(name) : .recognitionLeastSurePortion(name))
    }
}

extension MealItem {
    /// The tint for the lower of the item's confidences.
    fileprivate var confidenceTint: BiteColor {
        let lowest = [identityConfidence, portionConfidence].compactMap(\.self).min()
        switch lowest?.level {
        case .high: return .sage
        case .medium: return .macroCarbohydrates
        case .low, nil: return .brandOrange
        }
    }
}
