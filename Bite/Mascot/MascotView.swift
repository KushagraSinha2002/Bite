import BiteDesignSystem
import SwiftUI

/// Bite's expressions, backed by the 2D artwork until the 3D mascot arrives in Phase 4.
enum MascotExpression: CaseIterable {
    case idle
    case happy
    case curious
    case celebrating
    case sleepy
    case surprised
    case uhOh
    case empathy

    var image: ImageResource {
        switch self {
        case .idle: .mascotIdle
        case .happy: .mascotHappy
        case .curious: .mascotCurious
        case .celebrating: .mascotCelebrating
        case .sleepy: .mascotSleepy
        case .surprised: .mascotSurprised
        case .uhOh: .mascotUhOh
        case .empathy: .mascotEmpathy
        }
    }
}

/// The Bite mascot with a gentle float.
///
/// The float stops when the system Reduce Motion setting or Bite's own
/// "reduce animations" preference is on.
struct MascotView: View {
    var expression: MascotExpression = .idle
    var size: CGFloat = 168

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var preferences

    private var animates: Bool {
        !reduceMotion && !preferences.reduceBiteAnimations
    }

    var body: some View {
        Image(expression.image)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .modifier(FloatEffect(isActive: animates))
            .accessibilityElement()
            .accessibilityLabel(Text(.mascotAccessibilityLabel))
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("mascot")
    }
}

private struct FloatEffect: ViewModifier {
    let isActive: Bool

    func body(content: Content) -> some View {
        if isActive {
            content.phaseAnimator([0.0, -BiteSpacing.xSmall]) { view, offset in
                view.offset(y: offset)
            } animation: { _ in
                .easeInOut(duration: 2.4)
            }
        } else {
            content
        }
    }
}

#Preview("Expressions", traits: .seededDependencies) {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120))], spacing: BiteSpacing.large) {
            ForEach(MascotExpression.allCases, id: \.self) { expression in
                MascotView(expression: expression, size: 120)
            }
        }
        .padding(BiteSpacing.medium)
    }
    .background(.biteBackground)
}
