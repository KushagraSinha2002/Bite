import BiteDesignSystem
import SwiftUI

/// Settings: how meals and Bite are shown (PRD MIN-1) and, where the app can use it, the
/// opt-in Private Cloud Compute second look with what leaves the device (ADR-009).
struct SettingsView: View {
    let onFinish: () -> Void

    @Environment(AppPreferences.self) private var preferences
    @Environment(\.offersPrivateCloudCompute) private var offersPrivateCloudCompute

    var body: some View {
        @Bindable var preferences = preferences
        Form {
            Section {
                Toggle(isOn: $preferences.hideCalories) {
                    Text(.settingsHideCalories)
                }
                .accessibilityIdentifier("settings-hide-calories")
                Toggle(isOn: $preferences.reduceBiteAnimations) {
                    Text(.settingsReduceAnimations)
                }
                .accessibilityIdentifier("settings-reduce-animations")
            } header: {
                Text(.settingsDisplayHeader)
            } footer: {
                Text(.settingsDisplayFooter)
            }

            Section {
                Toggle(isOn: $preferences.cloudRecognitionEnabled) {
                    Text(.settingsCloudRecognition)
                }
                .accessibilityIdentifier("settings-cloud-recognition")
                .onChange(of: preferences.cloudRecognitionEnabled) { _, enabled in
                    if enabled { preferences.cloudRecognitionPrompted = true }
                }
                if offersPrivateCloudCompute {
                    Toggle(isOn: $preferences.privateCloudComputeEnabled) {
                        Label {
                            Text(.settingsPrivateCloudCompute)
                        } icon: {
                            Image(systemName: "lock.icloud")
                        }
                    }
                    .accessibilityIdentifier("settings-private-cloud-compute")
                }
            } header: {
                Text(.settingsRecognitionHeader)
            } footer: {
                VStack(alignment: .leading, spacing: BiteSpacing.small) {
                    if offersPrivateCloudCompute {
                        Text(.settingsRecognitionFooterWithPrivateCloud)
                    } else {
                        Text(.settingsCloudRecognitionFooter)
                    }
                    Text(.settingsVersion(marketingVersion, buildNumber))
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                        .padding(.top, BiteSpacing.xSmall)
                        .accessibilityIdentifier("settings-version")
                }
            }
        }
        .tint(BiteColor.prominentFill)
        .navigationTitle(Text(.settingsTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(role: .close, action: onFinish)
                    .accessibilityIdentifier("settings-close")
            }
        }
    }

    private var marketingVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    private var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
    }
}

#Preview(traits: .emptyDependencies) {
    NavigationStack {
        SettingsView {}
    }
    .environment(\.offersPrivateCloudCompute, true)
}
