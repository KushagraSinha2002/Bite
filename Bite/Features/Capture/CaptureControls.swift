import BiteDesignSystem
import SwiftUI

/// The round shutter button, as in the Camera app.
struct ShutterButton: View {
    let action: () -> Void

    @State private var presses = 0

    var body: some View {
        Button {
            presses += 1
            action()
        } label: {
            ZStack {
                Circle()
                    .strokeBorder(.white, lineWidth: 4)
                    .frame(width: 76, height: 76)
                Circle()
                    .fill(.white)
                    .frame(width: 62, height: 62)
            }
            .contentShape(Circle())
        }
        .buttonStyle(ShutterPressStyle())
        .accessibilityLabel(Text(.captureShutter))
        .accessibilityIdentifier("capture-shutter")
        .sensoryFeedback(.impact(weight: .light), trigger: presses)
    }
}

private struct ShutterPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// A round glass button for the camera's side controls.
struct CameraControlButton: View {
    let systemImage: String
    let label: Text
    var value: Text?
    var identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .frame(width: 52, height: 52)
                .contentShape(Circle())
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(label)
        .accessibilityValue(value ?? Text(verbatim: ""))
        .accessibilityIdentifier(identifier)
    }
}

/// The torch toggle, hidden when the camera has no torch.
struct TorchButton: View {
    let camera: any CameraControlling

    var body: some View {
        if camera.isTorchAvailable {
            CameraControlButton(
                systemImage: camera.isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill",
                label: Text(.captureTorch),
                value: Text(camera.isTorchOn ? .captureTorchOn : .captureTorchOff),
                identifier: "capture-torch"
            ) {
                Task { await camera.setTorch(!camera.isTorchOn) }
            }
        } else {
            Color.clear.frame(width: 52, height: 52)
        }
    }
}

/// Opens the photo picker.
struct LibraryButton: View {
    let action: () -> Void

    var body: some View {
        CameraControlButton(
            systemImage: "photo.on.rectangle",
            label: Text(.captureLibrary),
            identifier: "capture-library",
            action: action
        )
    }
}

/// A short instruction over the camera, on glass so it reads on any scene.
struct CameraHint: View {
    let text: Text

    var body: some View {
        text
            .font(.biteCallout.weight(.medium))
            .multilineTextAlignment(.center)
            .padding(.horizontal, BiteSpacing.medium)
            .padding(.vertical, BiteSpacing.xSmall)
            .glassEffect(.regular, in: .capsule)
    }
}
