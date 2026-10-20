import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Photo mode: the shutter, the photo library and the torch over the shared viewfinder.
struct PhotoModeView: View {
    let camera: any CameraControlling
    let model: CaptureViewModel
    var onPhoto: (DraftPhoto, MealSource) -> Void
    /// Shown when Gemini is turned on before the one-time consent sheet.
    var onRequestGeminiConsent: () -> Void = {}

    @Environment(AppPreferences.self) private var preferences

    var body: some View {
        VStack {
            Spacer()
            geminiPill
            HStack {
                LibraryButton { model.isLibraryPickerPresented = true }
                Spacer()
                ShutterButton(action: takePhoto)
                Spacer()
                TorchButton(camera: camera)
            }
            .padding(.horizontal, BiteSpacing.xLarge)
            .padding(.bottom, BiteSpacing.medium)
        }
    }

    private var geminiPill: some View {
        Toggle(isOn: geminiIsOn) {
            Text(.captureCloudRecognition)
                .font(.biteCallout.weight(.medium))
        }
        .tint(BiteColor.prominentFill)
        .padding(.horizontal, BiteSpacing.medium)
        .padding(.vertical, BiteSpacing.xSmall)
        .glassEffect(.regular, in: .capsule)
        .padding(.bottom, BiteSpacing.small)
        .fixedSize()
        .accessibilityIdentifier("capture-cloud-recognition")
    }

    private var geminiIsOn: Binding<Bool> {
        Binding(
            get: { preferences.cloudRecognitionEnabled },
            set: { enabled in
                if enabled, !preferences.cloudRecognitionPrompted {
                    onRequestGeminiConsent()
                } else {
                    preferences.cloudRecognitionEnabled = enabled
                    if enabled { preferences.cloudRecognitionPrompted = true }
                }
            }
        )
    }

    private func takePhoto() {
        Task {
            do {
                let data = try await camera.capturePhoto()
                onPhoto(DraftPhoto(data: data), .camera)
            } catch {
                model.fail(.imageUnreadable, input: .photo(fromLibrary: false))
            }
        }
    }
}
