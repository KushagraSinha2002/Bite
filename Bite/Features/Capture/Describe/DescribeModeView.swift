import BiteDesignSystem
import BiteDomain
import SwiftUI
import UIKit

/// Describe mode (PRD CAP-3, CAP-4): type the meal, or hold the microphone and say it.
/// Dictation fills the same field, so the transcript can be corrected before continuing.
struct DescribeModeView: View {
    @Bindable var model: CaptureViewModel

    @Environment(\.speechTranscriber) private var transcriber
    @Environment(\.locale) private var locale
    @State private var dictation: Dictation?
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BiteSpacing.medium) {
                Text(.describeTitle)
                    .font(.biteTitle)
                    .foregroundStyle(.biteTextPrimary)
                    .accessibilityAddTraits(.isHeader)

                TextField(text: $model.descriptionText, prompt: Text(.describePrompt), axis: .vertical) {
                    Text(.describeFieldLabel)
                }
                .font(.biteBody)
                .lineLimit(3...8)
                .focused($isFieldFocused)
                .disabled(dictation?.isActive == true)
                .biteCard()
                .accessibilityIdentifier("describe-field")

                if let dictation {
                    DictationControl(dictation: dictation) { startDictation(dictation) }
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(BiteSpacing.medium)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    isFieldFocused = false
                    model.submitDescription()
                } label: {
                    Text(.commonContinue)
                }
                .buttonStyle(.glassProminent)
                .tint(BiteColor.prominentFill)
                .disabled(!model.canSubmitDescription || dictation?.isActive == true)
                .accessibilityIdentifier("describe-continue")
            }
            ToolbarItem(placement: .keyboard) {
                HStack {
                    Spacer()
                    Button {
                        isFieldFocused = false
                    } label: {
                        Text(.commonDone)
                    }
                    .accessibilityIdentifier("describe-done")
                }
            }
        }
        .interactiveDismissDisabled(!model.descriptionText.isEmpty)
        .onChange(of: isFieldFocused) { _, focused in
            withAnimation(.snappy(duration: 0.2)) { model.isTypingDescription = focused }
        }
        .onAppear {
            if dictation == nil {
                dictation = Dictation(transcriber: transcriber)
            }
            if model.initialMode == .describe, model.descriptionText.isEmpty {
                isFieldFocused = true
            }
        }
        .onDisappear {
            dictation?.cancel()
            model.isTypingDescription = false
        }
    }

    private func startDictation(_ dictation: Dictation) {
        isFieldFocused = false
        let typedText = model.descriptionText
        dictation.start(locale: locale) { transcript in
            model.dictate(transcript, after: typedText)
        }
    }
}

/// The hold-to-talk microphone with its status line.
///
/// VoiceOver users can't hold, so the accessibility action toggles listening instead.
private struct DictationControl: View {
    let dictation: Dictation
    let onStart: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @State private var isPressing = false

    var body: some View {
        VStack(spacing: BiteSpacing.small) {
            microphone
            status
                .font(.biteCallout)
                .multilineTextAlignment(.center)
                .foregroundStyle(.biteTextSecondary)
            if dictation.problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                Button {
                    openURL(settings)
                } label: {
                    Text(.cameraOpenSettings)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.glass)
            }
        }
        .sensoryFeedback(.start, trigger: dictation.state == .listening) { _, isListening in isListening }
    }

    private var microphone: some View {
        ZStack {
            Circle()
                .fill(.biteBrandSoft)
                .frame(width: 96, height: 96)
                .scaleEffect(dictation.state == .listening && !reduceMotion ? 1.15 : 1)
                .opacity(dictation.state == .listening ? 1 : 0)
                .animation(
                    reduceMotion ? nil : .easeInOut(duration: 0.8).repeatForever(autoreverses: true),
                    value: dictation.state == .listening
                )
            Circle()
                .fill(.biteProminentFill)
                .frame(width: 72, height: 72)
                .scaleEffect(isPressing ? 0.92 : 1)
                .animation(.snappy(duration: 0.15), value: isPressing)
            Image(systemName: dictation.state == .listening ? "waveform" : "mic.fill")
                .font(.title.weight(.semibold))
                .foregroundStyle(.biteTextOnBrand)
                .contentTransition(.symbolEffect(.replace))
        }
        .frame(width: 112, height: 112)
        .contentShape(Circle())
        .onLongPressGesture(minimumDuration: .infinity, maximumDistance: 80) {
        } onPressingChanged: { pressing in
            isPressing = pressing
            if pressing {
                onStart()
            } else {
                dictation.finish()
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(.dictationButton))
        .accessibilityValue(dictation.state == .listening ? Text(.dictationListening) : Text(verbatim: ""))
        .accessibilityHint(Text(.dictationButtonHint))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            if dictation.isActive {
                dictation.finish()
            } else {
                onStart()
            }
        }
        .accessibilityIdentifier("describe-microphone")
    }

    @ViewBuilder private var status: some View {
        switch dictation.state {
        case .idle:
            if let problem = dictation.problem {
                Text(problem.message)
            } else {
                Text(.dictationHoldToTalk)
            }
        case .preparing(let progress?) where progress < 1:
            VStack(spacing: BiteSpacing.xxSmall) {
                ProgressView(value: progress)
                    .frame(maxWidth: 200)
                Text(.dictationDownloading)
            }
        case .preparing:
            Text(.dictationStarting)
        case .listening:
            Text(.dictationListening)
        case .finishing:
            Text(.dictationFinishing)
        }
    }
}

#if DEBUG
    #Preview("Describe", traits: .seededDependencies) {
        CaptureView(initialMode: .describe)
    }

    #Preview("Describe, dark", traits: .seededDependencies) {
        CaptureView(initialMode: .describe)
            .preferredColorScheme(.dark)
    }

    #Preview("Describe, AX5", traits: .seededDependencies) {
        CaptureView(initialMode: .describe)
            .dynamicTypeSize(.accessibility5)
    }
#endif
