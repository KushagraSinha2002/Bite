import BiteDesignSystem
import SwiftUI

/// One-time explanation before Bite sends a meal photo to Gemini (ADR-011).
struct GeminiConsentView: View {
    let onAllow: () -> Void
    let onNotNow: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: BiteSpacing.large) {
                Text(.geminiConsentBody)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .accessibilityIdentifier("gemini-consent-body")
                Spacer()
                Button(action: onAllow) {
                    Text(.geminiConsentAllow)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("gemini-consent-allow")
                Button(action: onNotNow) {
                    Text(.geminiConsentNotNow)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("gemini-consent-not-now")
            }
            .padding(BiteSpacing.xLarge)
            .navigationTitle(Text(.geminiConsentTitle))
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("gemini-consent")
        }
        .presentationDetents([.medium])
        .interactiveDismissDisabled()
    }
}
