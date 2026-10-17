import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Photo mode: the shutter, the photo library and the torch over the shared viewfinder.
struct PhotoModeView: View {
    let camera: any CameraControlling
    let model: CaptureViewModel
    var onPhoto: (DraftPhoto, MealSource) -> Void

    var body: some View {
        VStack {
            Spacer()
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
