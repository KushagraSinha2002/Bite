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
                if offersPrivateCloudCompute {
                    Text(.settingsRecognitionFooterWithPrivateCloud)
                } else {
                    Text(.settingsCloudRecognitionFooter)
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
}

#Preview(traits: .emptyDependencies) {
    NavigationStack {
        SettingsView {}
    }
    .environment(\.offersPrivateCloudCompute, true)
}
