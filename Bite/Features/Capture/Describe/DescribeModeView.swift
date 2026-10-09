import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Describe mode (PRD CAP-3, CAP-4): type the meal, or tap Start speaking and say it.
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
                .submitLabel(.done)
                .focused($isFieldFocused)
                .disabled(dictation?.isActive == true)
                .biteCard()
                .accessibilityIdentifier("describe-field")
            }
            .padding(BiteSpacing.medium)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .contentShape(.rect)
        .onTapGesture { isFieldFocused = false }
        .safeAreaInset(edge: .bottom) {
            if let dictation {
                DictationDock(dictation: dictation) { startDictation(dictation) }
                    .frame(maxWidth: 600)
            }
        }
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
        }
        .interactiveDismissDisabled(!model.descriptionText.isEmpty)
        .onChange(of: model.descriptionText) { _, text in
            // Return closes the keyboard; a meal description has no line breaks.
            guard text.contains("\n") else { return }
            model.descriptionText = text.replacing("\n", with: " ")
                .trimmingCharacters(in: .whitespaces)
            isFieldFocused = false
        }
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
