import SwiftUI

/// A rounded bubble with a tail pointing up at the mascot above it.
///
/// Content should be short (one or two lines). The bubble is solid, not glass: Liquid Glass
/// is reserved for floating controls.
public struct SpeechBubble<Content: View>: View {
    private let content: Content

    /// Creates a bubble around `content`.
    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    /// The bubble's view hierarchy.
    public var body: some View {
        content
            .font(.biteBody)
            .foregroundStyle(.biteTextPrimary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, BiteSpacing.medium)
            .padding(.vertical, BiteSpacing.small)
            .padding(.top, SpeechBubbleShape.tailHeight)
            .background {
                SpeechBubbleShape()
                    .fill(.biteSurface)
                    .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
            }
            .accessibilityElement(children: .combine)
    }
}

/// A continuous rounded rectangle with a centred tail on its top edge.
nonisolated struct SpeechBubbleShape: Shape {
    static let tailHeight: CGFloat = 10
    static let tailWidth: CGFloat = 20

    func path(in rect: CGRect) -> Path {
        let body = CGRect(
            x: rect.minX,
            y: rect.minY + Self.tailHeight,
            width: rect.width,
            height: max(rect.height - Self.tailHeight, 0)
        )
        var path = Path()
        path.addRoundedRect(
            in: body,
            cornerSize: CGSize(width: BiteRadius.large, height: BiteRadius.large),
            style: .continuous
        )
        path.move(to: CGPoint(x: body.midX - Self.tailWidth / 2, y: body.minY + 1))
        path.addQuadCurve(
            to: CGPoint(x: body.midX, y: rect.minY),
            control: CGPoint(x: body.midX - Self.tailWidth / 4, y: body.minY)
        )
        path.addQuadCurve(
            to: CGPoint(x: body.midX + Self.tailWidth / 2, y: body.minY + 1),
            control: CGPoint(x: body.midX + Self.tailWidth / 4, y: body.minY)
        )
        path.closeSubpath()
        return path
    }
}

#Preview("Light", traits: .sizeThatFitsLayout) {
    SpeechBubble {
        Text(verbatim: "Hi! Snap your first meal and I'll do the counting.")
    }
    .padding(BiteSpacing.large)
    .background(.biteBackground)
}

#Preview("Dark", traits: .sizeThatFitsLayout) {
    SpeechBubble {
        Text(verbatim: "Hi! Snap your first meal and I'll do the counting.")
    }
    .padding(BiteSpacing.large)
    .background(.biteBackground)
    .preferredColorScheme(.dark)
}
