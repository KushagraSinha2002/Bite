import BiteDesignSystem
import SwiftUI

/// The attribution Open Food Facts' ODbL licence asks for wherever its values appear.
/// Used by the editor's item cards and meal detail.
struct OpenFoodFactsCredit: View {
    var body: some View {
        if let url = URL(string: "https://world.openfoodfacts.org") {
            Link(destination: url) {
                Text(.openFoodFactsCredit)
                    .font(.biteCaption)
                    .foregroundStyle(.biteTextSecondary)
                    .multilineTextAlignment(.leading)
            }
        }
    }
}

#Preview("Light", traits: .sizeThatFitsLayout) {
    OpenFoodFactsCredit()
        .padding(BiteSpacing.medium)
        .background(.biteSurface)
}

#Preview("Dark", traits: .sizeThatFitsLayout) {
    OpenFoodFactsCredit()
        .padding(BiteSpacing.medium)
        .background(.biteSurface)
        .preferredColorScheme(.dark)
}
