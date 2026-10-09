import SwiftUI

extension View {
    /// Places the view on a card: Bite's surface colour, medium continuous corners and
    /// the default content margin. Cards are solid; Liquid Glass is for floating controls.
    public func biteCard() -> some View {
        padding(BiteSpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.biteSurface, in: BiteRadius.shape(BiteRadius.medium))
    }
}

#Preview("Light", traits: .sizeThatFitsLayout) {
    Text(verbatim: "Card content")
        .foregroundStyle(.biteTextPrimary)
        .biteCard()
        .padding(BiteSpacing.large)
        .background(.biteBackground)
}

#Preview("Dark", traits: .sizeThatFitsLayout) {
    Text(verbatim: "Card content")
        .foregroundStyle(.biteTextPrimary)
        .biteCard()
        .padding(BiteSpacing.large)
        .background(.biteBackground)
        .preferredColorScheme(.dark)
}
