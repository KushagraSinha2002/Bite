import BiteDesignSystem
import BiteDomain
import SwiftUI
import UIKit

/// A meal's small photo, loaded in the background, with its category symbol until then
/// or when there is no photo. Decorative: the row around it carries the meal's name.
struct MealThumbnail: View {
    let photo: MealPhoto?
    let category: MealCategory
    /// A photo not yet saved, shown instead of `photo` while a meal is being confirmed.
    var draftPhoto: DraftPhoto?

    @ScaledMetric(relativeTo: .headline) private var size: CGFloat = 48
    @Environment(\.photoStore) private var photoStore
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Rectangle().fill(.biteSurfaceMuted)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: category.symbolName)
                    .font(.biteHeadline)
                    .foregroundStyle(.biteTextSecondary)
            }
        }
        .frame(width: min(size, 80), height: min(size, 80))
        .clipShape(BiteRadius.shape(BiteRadius.small))
        .accessibilityHidden(true)
        .task(id: draftPhoto?.id ?? photo?.id) {
            image = nil
            if let draftPhoto {
                image = await Self.decode(draftPhoto.data)
            } else if let photo, let url = try? await photoStore.thumbnailURL(for: photo) {
                image = await Self.decode(url)
            }
        }
    }

    @concurrent private static func decode(_ url: URL) async -> UIImage? {
        await UIImage(contentsOfFile: url.path(percentEncoded: false))?.byPreparingForDisplay()
    }

    @concurrent private static func decode(_ data: Data) async -> UIImage? {
        await UIImage(data: data)?.byPreparingThumbnail(ofSize: CGSize(width: 240, height: 240))
    }
}

extension MealCategory {
    /// The SF Symbol for the category, used when a meal has no photo.
    var symbolName: String {
        switch self {
        case .food: "fork.knife"
        case .water: "drop.fill"
        case .tea: "cup.and.saucer.fill"
        case .coffee: "mug.fill"
        case .alcohol: "wineglass.fill"
        case .otherDrink: "takeoutbag.and.cup.and.straw.fill"
        }
    }
}

#Preview("Light", traits: .seededDependencies) {
    ThumbnailPreview()
}

#Preview("Dark", traits: .seededDependencies) {
    ThumbnailPreview()
        .preferredColorScheme(.dark)
}

#Preview("AX5", traits: .seededDependencies) {
    ThumbnailPreview()
        .dynamicTypeSize(.accessibility5)
}

private struct ThumbnailPreview: View {
    var body: some View {
        HStack(spacing: BiteSpacing.small) {
            ForEach(MealCategory.allCases, id: \.self) { category in
                MealThumbnail(photo: nil, category: category)
            }
        }
        .padding(BiteSpacing.medium)
        .background(.biteSurface)
    }
}
