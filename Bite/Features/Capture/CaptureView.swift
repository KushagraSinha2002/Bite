import BiteDesignSystem
import SwiftUI

/// Placeholder for meal capture. It proves the zoom transition from Home; the camera arrives in Phase 1.
struct CaptureView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label {
                    Text(.capturePlaceholderTitle)
                } icon: {
                    Image(.mascotCurious)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 120, height: 120)
                        .accessibilityHidden(true)
                }
            } description: {
                Text(.capturePlaceholderMessage)
            }
            .background(.biteBackground)
            .navigationTitle(Text(.captureTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) {
                        dismiss()
                    }
                    .accessibilityIdentifier("capture-close")
                }
            }
        }
        .accessibilityIdentifier("capture-sheet")
    }
}

#Preview("Light") {
    CaptureView()
}

#Preview("Dark") {
    CaptureView()
        .preferredColorScheme(.dark)
}
