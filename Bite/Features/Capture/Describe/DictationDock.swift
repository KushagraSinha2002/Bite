import BiteDesignSystem
import SwiftUI
import UIKit

/// The dictation controls at the bottom of Describe, within reach of the thumb: Start speaking,
/// then a live waveform with Stop while listening.
struct DictationDock: View {
    let dictation: Dictation
    let onStart: () -> Void

    @Environment(\.openURL) private var openURL
    /// Bumped by Start and Stop so the tap is felt before recording mutes haptics.
    @State private var tapFeedback = 0

    var body: some View {
        VStack(spacing: BiteSpacing.xSmall) {
            if dictation.state == .idle, let problem = dictation.problem {
                Text(problem.message)
                    .font(.biteCallout)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.biteTextSecondary)
                if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                    Button {
                        openURL(settings)
                    } label: {
                        Text(.cameraOpenSettings)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.glass)
                }
            }
            control
        }
        .padding(.horizontal, BiteSpacing.medium)
        .padding(.bottom, BiteSpacing.xSmall)
        .animation(.snappy(duration: 0.2), value: dictation.state)
        .sensoryFeedback(.impact(weight: .medium), trigger: tapFeedback)
        .sensoryFeedback(.error, trigger: dictation.problem) { _, problem in problem != nil }
        .onChange(of: dictation.state == .listening) { _, isListening in
            if isListening {
                AccessibilityNotification.Announcement(String(localized: .dictationListening)).post()
            }
        }
    }

    @ViewBuilder private var control: some View {
        switch dictation.state {
        case .idle:
            Button {
                tapFeedback += 1
                onStart()
            } label: {
                Label {
                    Text(.dictationStart)
                } icon: {
                    Image(systemName: "mic.fill")
                }
                .font(.biteHeadline)
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.glassProminent)
            .tint(BiteColor.prominentFill)
            .controlSize(.large)
            .accessibilityHint(Text(.dictationButtonHint))
            .accessibilityIdentifier("describe-microphone")
        case .preparing(let progress?) where progress < 1:
            status {
                ProgressView(value: progress)
                Text(.dictationDownloading)
            }
        case .preparing:
            status {
                ProgressView()
                Text(.dictationStarting)
            }
        case .listening:
            HStack(spacing: BiteSpacing.small) {
                DictationWaveform(levels: dictation.levels)
                    .padding(.leading, BiteSpacing.small)
                Button {
                    tapFeedback += 1
                    dictation.finish()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.biteTextOnBrand)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(.biteProminentFill))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(.dictationStop))
                .accessibilityValue(Text(.dictationListening))
                .accessibilityIdentifier("describe-stop")
            }
            .padding(BiteSpacing.xxSmall)
            .glassEffect(.regular, in: .capsule)
        case .finishing:
            status {
                ProgressView()
                Text(.dictationFinishing)
            }
        }
    }

    private func status(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: BiteSpacing.small) {
            content()
        }
        .font(.biteCallout)
        .foregroundStyle(.biteTextSecondary)
        .padding(.horizontal, BiteSpacing.medium)
        .frame(maxWidth: .infinity, minHeight: 56)
        .glassEffect(.regular, in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

/// Thin bars of recent microphone levels, newest on the right, growing from the centre like a
/// voice memo. Older bars fade so the eye follows the newest sound.
struct DictationWaveform: View {
    let levels: [Double]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let barWidth: CGFloat = 3
    private let minimumHeight: CGFloat = 3
    private let maximumHeight: CGFloat = 36

    var body: some View {
        let padded = Array(repeating: 0, count: max(Dictation.levelHistory - levels.count, 0)) + levels
        HStack(spacing: barWidth) {
            ForEach(padded.indices, id: \.self) { index in
                Capsule()
                    .fill(.biteProminentFill)
                    .frame(width: barWidth, height: height(for: padded[index]))
                    .opacity(0.35 + 0.65 * Double(index) / Double(max(padded.count - 1, 1)))
            }
        }
        .frame(maxWidth: .infinity, minHeight: maximumHeight)
        .animation(reduceMotion ? nil : .linear(duration: 0.05), value: levels)
        .accessibilityHidden(true)
    }

    private func height(for level: Double) -> CGFloat {
        minimumHeight + (maximumHeight - minimumHeight) * min(max(level, 0), 1)
    }
}

#if DEBUG
    #Preview("Waveform") {
        DictationWaveform(levels: (0..<40).map { 0.5 + 0.5 * sin(Double($0) / 3) })
            .padding()
    }
#endif
