import SwiftUI

/// A small symbol plus short text, for facts about a value such as where it came from.
///
/// The words carry the meaning; the symbol only supports them, so colour and shape are
/// never the only signal.
public struct BiteBadge: View {
    private let title: Text
    private let systemImage: String

    /// Creates a badge with `title` and an SF Symbol.
    public init(_ title: Text, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    /// The badge's view hierarchy.
    public var body: some View {
        Label {
            title
        } icon: {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
        }
        .labelStyle(.titleAndIcon)
        .font(.biteCaption.weight(.medium))
        .foregroundStyle(.biteTextSecondary)
        .padding(.horizontal, BiteSpacing.xSmall)
        .padding(.vertical, BiteSpacing.xxSmall)
        .background(.biteSurfaceMuted, in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light", traits: .sizeThatFitsLayout) {
    BadgePreview()
}

#Preview("Dark", traits: .sizeThatFitsLayout) {
    BadgePreview()
        .preferredColorScheme(.dark)
}

#Preview("AX5", traits: .sizeThatFitsLayout) {
    BadgePreview()
        .dynamicTypeSize(.accessibility5)
}

private struct BadgePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            BiteBadge(Text(verbatim: "From label"), systemImage: "doc.text.viewfinder")
            BiteBadge(Text(verbatim: "Time from photo"), systemImage: "clock")
        }
        .padding(BiteSpacing.large)
        .background(.biteSurface)
    }
}
