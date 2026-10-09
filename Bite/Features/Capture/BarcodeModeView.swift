import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Barcode mode: reads EAN-13, EAN-8 and UPC-E codes while the camera runs (PRD CAP-5).
///
/// A code counts once two consecutive frames agree and its check digit passes. VoiceOver
/// announces it and the sheet plays a success haptic.
struct BarcodeModeView: View {
    let camera: any CameraControlling
    let model: CaptureViewModel

    var body: some View {
        VStack(spacing: BiteSpacing.large) {
            Spacer()
            ScanGuide(shape: .barcode)
            CameraHint(text: Text(.captureBarcodeHint))
            Spacer()
            HStack {
                Spacer()
                TorchButton(camera: camera)
            }
            .padding(.horizontal, BiteSpacing.xLarge)
            .padding(.bottom, BiteSpacing.medium)
        }
        .task(id: camera.status == .running) {
            guard camera.status == .running else { return }
            for await barcode in camera.barcodes() {
                AccessibilityNotification.Announcement(String(localized: .captureBarcodeFound)).post()
                model.analyze(.barcode(barcode))
                break
            }
        }
    }
}
