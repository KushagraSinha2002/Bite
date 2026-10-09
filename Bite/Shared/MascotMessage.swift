import BiteDesignSystem
import SwiftUI

/// Bite saying something, with optional actions underneath.
///
/// Used for empty states, the "still learning" photo message and every failure state,
/// so they all look and read the same way.
struct MascotMessage<Actions: View>: View {
    private let expression: MascotExpression
    private let title: Text?
    private let message: Text
    private let actions: Actions

    /// A message with actions, such as "Try again".
    init(expression: MascotExpression, title: Text? = nil, message: Text, @ViewBuilder actions: () -> Actions) {
        self.expression = expression
        self.title = title
        self.message = message
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: BiteSpacing.medium) {
            VStack(spacing: BiteSpacing.small) {
                MascotView(expression: expression, size: 120)
                SpeechBubble {
                    VStack(spacing: BiteSpacing.xxSmall) {
                        if let title {
                            title
                                .font(.biteHeadline)
                                .accessibilityAddTraits(.isHeader)
                        }
                        message
                    }
                }
                .frame(maxWidth: 360)
            }
            VStack(spacing: BiteSpacing.xSmall) {
                actions
            }
            .frame(maxWidth: 360)
        }
        .padding(BiteSpacing.medium)
        .frame(maxWidth: .infinity)
    }
}

extension MascotMessage where Actions == EmptyView {
    /// A message without actions, such as an empty state.
    init(expression: MascotExpression, title: Text? = nil, message: Text) {
        self.init(expression: expression, title: title, message: message) { EmptyView() }
    }
}

#Preview("Light", traits: .seededDependencies) {
    MascotMessagePreview()
}

#Preview("Dark", traits: .seededDependencies) {
    MascotMessagePreview()
        .preferredColorScheme(.dark)
}

#Preview("AX5", traits: .seededDependencies) {
    MascotMessagePreview()
        .dynamicTypeSize(.accessibility5)
}

private struct MascotMessagePreview: View {
    var body: some View {
        ScrollView {
            MascotMessage(expression: .sleepy, title: Text(.diaryEmptyTitle), message: Text(.diaryEmptyMessage))
            MascotMessage(expression: .uhOh, message: Text(verbatim: "I couldn't read that label.")) {
                Button {
                } label: {
                    Text(verbatim: "Retake")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .tint(BiteColor.prominentFill)
            }
        }
        .background(.biteBackground)
    }
}
