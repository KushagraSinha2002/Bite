import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Label mode: photograph or pick a nutrition label, read on-device (PRD CAP-6).
///
/// The label photo is only read, never kept. After a barcode the database didn't know,
/// the hint names that product and the barcode travels with the reading.
struct LabelModeView: View {
    let camera: any CameraControlling
    let model: CaptureViewModel

    var body: some View {
        VStack(spacing: BiteSpacing.large) {
            Spacer()
            ScanGuide(shape: .label)
            CameraHint(text: Text(model.pendingBarcode == nil ? .captureLabelHint : .captureLabelHintForProduct))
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
                model.analyze(.label(imageData: data, barcode: model.pendingBarcode))
            } catch {
                model.fail(.labelUnreadable, input: .label)
            }
        }
    }
}
