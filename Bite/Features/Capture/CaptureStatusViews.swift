import BiteDesignSystem
import SwiftUI
import UIKit

/// Progress while a capture is analysed or a library photo loads, with Cancel.
struct AnalyzingView: View {
    let message: LocalizedStringResource
    /// Determinate progress from 0 to 1, or `nil` for a spinner.
    var progress: Double?
    /// Extra lines rotated on a timer. Honest status copy, not live model stages.
    var detailSteps: [LocalizedStringResource] = []
    let onCancel: () -> Void

    @Environment(AppPreferences.self) private var preferences
    @State private var step = 0

    var body: some View {
        VStack(spacing: BiteSpacing.medium) {
            if let progress, progress > 0 {
                ProgressView(value: progress)
                    .frame(maxWidth: 200)
            } else {
                ProgressView()
                    .controlSize(.large)
            }
            Text(message)
                .font(.biteHeadline)
                .multilineTextAlignment(.center)
            if let detail {
                Text(detail)
                    .font(.biteCallout)
                    .foregroundStyle(.biteTextSecondary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("capture-analyzing-detail")
            }
            Button(role: .cancel, action: onCancel) {
                Text(.commonCancel)
                    .frame(minWidth: 120, minHeight: 44)
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier("capture-cancel-analysis")
        }
        .padding(BiteSpacing.large)
        .glassEffect(.regular, in: BiteRadius.shape(BiteRadius.large))
        .padding(BiteSpacing.large)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("capture-analyzing")
        .task(id: detailSteps.count) {
            guard detailSteps.count > 1, !preferences.reduceBiteAnimations else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(1_400))
                guard !Task.isCancelled else { return }
                step = (step + 1) % detailSteps.count
            }
        }
    }

    private var detail: LocalizedStringResource? {
        guard !detailSteps.isEmpty else { return nil }
        return detailSteps[min(step, detailSteps.count - 1)]
    }
}

extension CaptureInput {
    /// What Bite says while analysing this input.
    var progressMessage: LocalizedStringResource {
        switch self {
        case .photo: .captureAnalyzingPhoto
        case .text, .voice: .captureAnalyzingDescription
        case .barcode: .captureAnalyzingBarcode
        case .label: .captureAnalyzingLabel
        }
    }

    /// Timed analysing lines for a photo; empty for other inputs.
    func progressDetails(cloudEnabled: Bool) -> [LocalizedStringResource] {
        guard case .photo = self else { return [] }
        if cloudEnabled {
            return [
                .captureAnalyzingGeminiSend, .captureAnalyzingGeminiNaming, .captureAnalyzingGeminiPortions,
            ]
        }
        return [.captureAnalyzingOnDevice, .captureAnalyzingCatalog]
    }
}

/// A failure state: Bite's message and the actions for this error (PRD REC-8).
struct CaptureFailureView: View {
    let content: FailureContent
    let perform: (FailureAction) -> Void

    var body: some View {
        ScrollView {
            MascotMessage(expression: content.expression, message: Text(content.message)) {
                ForEach(Array(content.actions.enumerated()), id: \.element) { index, action in
                    FailureActionButton(action: action, isPrimary: index == 0) { perform(action) }
                }
            }
            .padding(.top, BiteSpacing.xLarge)
        }
        .accessibilityIdentifier("capture-failure")
    }
}

private struct FailureActionButton: View {
    let action: FailureAction
    let isPrimary: Bool
    let perform: () -> Void

    var body: some View {
        if isPrimary {
            button.buttonStyle(.glassProminent).tint(BiteColor.prominentFill)
        } else {
            button.buttonStyle(.glass)
        }
    }

    private var button: some View {
        Button(action: perform) {
            Text(action.title)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .accessibilityIdentifier("failure-action-\(String(describing: action))")
    }
}

/// Why the camera can't be shown, if it can't.
enum CameraProblem: Equatable {
    case denied
    case restricted
    case interrupted(CameraInterruption)
    case unavailable
    case failed

    init?(access: CameraAccess, status: CameraStatus) {
        switch (access, status) {
        case (.denied, _): self = .denied
        case (.restricted, _): self = .restricted
        case (_, .interrupted(let reason)): self = .interrupted(reason)
        case (_, .unavailable): self = .unavailable
        case (_, .failed): self = .failed
        default: return nil
        }
    }

    var message: LocalizedStringResource {
        switch self {
        case .denied: .cameraDeniedMessage
        case .restricted: .cameraRestrictedMessage
        case .interrupted(.inUseByAnotherApp): .cameraInUseMessage
        case .interrupted(.systemPressure): .cameraTooWarmMessage
        case .interrupted(.multitasking): .cameraMultitaskingMessage
        case .interrupted(.other): .cameraPausedMessage
        case .unavailable: .cameraUnavailableMessage
        case .failed: .cameraFailedMessage
        }
    }
}

/// Explains why the camera isn't available and offers the modes that still work.
struct CameraProblemView: View {
    let problem: CameraProblem
    let onChooseLibrary: () -> Void
    let onDescribe: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            MascotMessage(expression: problem == .denied ? .empathy : .uhOh, message: Text(problem.message)) {
                if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                    Button {
                        openURL(settings)
                    } label: {
                        Text(.cameraOpenSettings)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(BiteColor.prominentFill)
                    .accessibilityIdentifier("camera-open-settings")
                }
                Button(action: onChooseLibrary) {
                    Text(.captureLibrary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.glass)
                Button(action: onDescribe) {
                    Text(.cameraDescribeInstead)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.glass)
            }
            .padding(.top, BiteSpacing.xLarge)
        }
        .background(.biteBackground)
        .accessibilityIdentifier("camera-problem")
    }
}
