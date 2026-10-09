import BiteDesignSystem
import BiteDomain
import SwiftUI
import UIKit

/// A meal's full-size photo at the top of meal detail, with pinch to zoom.
///
/// Dedicated rather than a large ``MealThumbnail``: it loads the original, not the
/// thumbnail, and zooms.
struct MealPhotoHeader: View {
    let photo: MealPhoto

    @Environment(\.photoStore) private var photoStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var image: UIImage?
    @State private var didFail = false
    @State private var zoom: CGFloat = 1

    var body: some View {
        Rectangle()
            .fill(.biteSurfaceMuted)
            .frame(height: 300)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(zoom)
                        .transition(.opacity)
                } else if didFail {
                    Image(systemName: "photo")
                        .font(.biteTitle)
                        .foregroundStyle(.biteTextSecondary)
                } else {
                    ProgressView()
                }
            }
            .clipShape(BiteRadius.shape(BiteRadius.large))
            .gesture(
                MagnifyGesture()
                    .onChanged { value in
                        zoom = min(max(value.magnification, 1), 4)
                    }
                    .onEnded { _ in
                        withAnimation(reduceMotion ? nil : .snappy) { zoom = 1 }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(Text(.mealDetailPhoto))
            .accessibilityAddTraits(.isImage)
            .task(id: photo.id) {
                guard let url = try? await photoStore.imageURL(for: photo), let loaded = await Self.decode(url) else {
                    didFail = true
                    return
                }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { image = loaded }
            }
    }

    @concurrent private static func decode(_ url: URL) async -> UIImage? {
        await UIImage(contentsOfFile: url.path(percentEncoded: false))?.byPreparingForDisplay()
    }
}

#Preview("Light", traits: .seededDependencies) {
    MealPhotoHeader(photo: MealPhoto(mealID: UUID(), fileName: "missing.jpg", role: .primary))
        .padding(BiteSpacing.medium)
        .background(.biteBackground)
}

#Preview("Dark", traits: .seededDependencies) {
    MealPhotoHeader(photo: MealPhoto(mealID: UUID(), fileName: "missing.jpg", role: .primary))
        .padding(BiteSpacing.medium)
        .background(.biteBackground)
        .preferredColorScheme(.dark)
}
