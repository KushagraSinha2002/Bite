import BiteDesignSystem
import SwiftUI

/// Shown when the database cannot be opened at launch. Offers a retry instead of crashing.
struct StoreFailureView: View {
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(.storeFailureTitle)
            } icon: {
                Image(.mascotUhOh)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120, height: 120)
                    .accessibilityHidden(true)
            }
        } description: {
            Text(.storeFailureMessage)
        } actions: {
            Button(action: retry) {
                Text(.storeFailureRetry)
            }
            .buttonStyle(.glassProminent)
            .tint(BiteColor.prominentFill)
        }
        .background(.biteBackground)
    }
}

#Preview("Light") {
    StoreFailureView(retry: {})
}

#Preview("Dark") {
    StoreFailureView(retry: {})
        .preferredColorScheme(.dark)
}
