import AVFoundation
import BiteDesignSystem
import SwiftUI
import UIKit

/// The live viewfinder, filling its frame. Tapping focuses and exposes at that point.
struct CameraPreview: View {
    let camera: any CameraControlling

    @State private var focusPoint: CGPoint?
    @State private var focusTrigger = 0

    var body: some View {
        ZStack {
            if let session = camera.previewSession {
                PreviewLayerView(session: session) { layerPoint, devicePoint in
                    focusPoint = layerPoint
                    focusTrigger += 1
                    Task { await camera.focus(atDevicePoint: devicePoint) }
                }
            } else {
                #if DEBUG
                    SimulatedViewfinder()
                #else
                    Rectangle().fill(.black)
                #endif
            }
            if let focusPoint {
                FocusIndicator(trigger: focusTrigger)
                    .position(focusPoint)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// A brief square where the user tapped to focus.
private struct FocusIndicator: View {
    let trigger: Int

    @State private var isVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        BiteRadius.shape(BiteRadius.small)
            .stroke(.biteBrandOrange, lineWidth: 2)
            .frame(width: 72, height: 72)
            .scaleEffect(isVisible && !reduceMotion ? 1 : 1.3)
            .opacity(isVisible ? 1 : 0)
            .task(id: trigger) {
                withAnimation(.snappy(duration: 0.2)) { isVisible = true }
                try? await Task.sleep(for: .seconds(1))
                withAnimation(.easeOut(duration: 0.3)) { isVisible = false }
            }
    }
}

private struct PreviewLayerView: UIViewRepresentable {
    let session: CameraSession
    let onTap: (_ layerPoint: CGPoint, _ devicePoint: CGPoint) -> Void

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session.session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.onTap = onTap
        return view
    }

    func updateUIView(_ view: PreviewUIView, context: Context) {
        view.onTap = onTap
    }
}

private final class PreviewUIView: UIView {
    var onTap: ((CGPoint, CGPoint) -> Void)?

    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    var previewLayer: AVCaptureVideoPreviewLayer {
        // The layer class is fixed above, so the cast always succeeds.
        layer as? AVCaptureVideoPreviewLayer ?? AVCaptureVideoPreviewLayer()
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    }

    required init?(coder: NSCoder) {
        nil
    }

    @objc private func tapped(_ recognizer: UITapGestureRecognizer) {
        let point = recognizer.location(in: self)
        onTap?(point, previewLayer.captureDevicePointConverted(fromLayerPoint: point))
    }
}

/// The frame that shows where to hold a barcode or a label.
struct ScanGuide: View {
    enum Shape {
        /// Wide and short, for barcodes.
        case barcode
        /// Tall, for nutrition labels.
        case label

        var aspectRatio: CGFloat {
            switch self {
            case .barcode: 2.2
            case .label: 0.72
            }
        }
    }

    let shape: Shape

    var body: some View {
        BiteRadius.shape(BiteRadius.large)
            .strokeBorder(.white.opacity(0.9), style: StrokeStyle(lineWidth: 3, dash: [18, 10]))
            .aspectRatio(shape.aspectRatio, contentMode: .fit)
            .padding(.horizontal, BiteSpacing.xLarge)
            .shadow(color: .black.opacity(0.3), radius: 8)
            .accessibilityHidden(true)
    }
}
