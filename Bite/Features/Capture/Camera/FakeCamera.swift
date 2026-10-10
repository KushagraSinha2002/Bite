#if DEBUG
    import BiteDesignSystem
    import BiteDomain
    import Observation
    import SwiftUI
    import UIKit

    /// A camera for the simulator, previews and UI tests. Debug builds only.
    ///
    /// Photos are a drawn plate; a scripted barcode is "seen" shortly after scanning starts.
    @Observable
    final class FakeCamera: CameraControlling {
        private(set) var access: CameraAccess
        private(set) var status: CameraStatus = .stopped
        let isTorchAvailable = true
        private(set) var isTorchOn = false
        let previewSession: CameraSession? = nil

        @ObservationIgnored private let barcode: Barcode?
        @ObservationIgnored private var barcodeTask: Task<Void, Never>?

        init(access: CameraAccess = .authorized, barcode: Barcode? = nil) {
            self.access = access
            self.barcode = barcode
        }

        func requestAccess() async {
            if access == .notDetermined {
                access = .authorized
            }
        }

        func start() async {
            if access == .authorized {
                status = .running
            }
        }

        func stop() async {
            status = .stopped
            isTorchOn = false
            await stopBarcodes()
        }

        func capturePhoto() async throws(CameraError) -> Data {
            guard status == .running, let data = Self.samplePhoto() else { throw .notRunning }
            return data
        }

        func setTorch(_ isOn: Bool) async {
            isTorchOn = isOn
        }

        func focus(atDevicePoint point: CGPoint) async {}

        func barcodes() -> AsyncStream<Barcode> {
            barcodeTask?.cancel()
            let (stream, continuation) = AsyncStream.makeStream(of: Barcode.self)
            let barcode = barcode
            barcodeTask = Task {
                try? await Task.sleep(for: .milliseconds(600))
                if let barcode, !Task.isCancelled {
                    continuation.yield(barcode)
                }
            }
            continuation.onTermination = { [weak self] _ in
                Task { @MainActor in self?.barcodeTask?.cancel() }
            }
            return stream
        }

        func stopBarcodes() async {
            barcodeTask?.cancel()
            barcodeTask = nil
        }

        func setPrefersDepth(_ prefersDepth: Bool) async {}

        /// A plate of food drawn as a JPEG, standing in for a camera photo.
        static func samplePhoto() -> Data? {
            let size = CGSize(width: 1200, height: 900)
            let image = UIGraphicsImageRenderer(size: size).image { context in
                UIColor(red: 0.96, green: 0.92, blue: 0.86, alpha: 1).setFill()
                context.fill(CGRect(origin: .zero, size: size))
                UIColor.white.setFill()
                context.cgContext.fillEllipse(in: CGRect(x: 300, y: 150, width: 600, height: 600))
                UIColor(red: 0.91, green: 0.55, blue: 0.2, alpha: 1).setFill()
                context.cgContext.fillEllipse(in: CGRect(x: 420, y: 270, width: 360, height: 360))
            }
            return image.jpegData(compressionQuality: 0.9)
        }
    }

    /// What the fake camera shows instead of a live preview.
    struct SimulatedViewfinder: View {
        var body: some View {
            ZStack {
                LinearGradient(
                    colors: [BiteColor.plum.light.color, BiteColor.brandOrange.light.color],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Image(systemName: "fork.knife.circle")
                    .font(.system(size: 96, weight: .light))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .accessibilityHidden(true)
        }
    }
#endif
