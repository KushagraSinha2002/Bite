import CoreGraphics
import CoreImage
import Foundation
import Vision

/// Finds separate foreground objects in a meal photo (plates, bowls, cups, pieces) and crops
/// each one, so a classifier can name them separately.
public enum RegionFinder {
    /// The most crops returned, largest instances first in Vision's order.
    public static let maxRegions = 6

    /// Crops of each foreground instance in `image`, masked to the instance. Empty when Vision
    /// finds no foreground or fails.
    public static func crops(of image: CGImage) async -> [CGImage] {
        let handler = ImageRequestHandler(image)
        guard let observation = try? await handler.perform(GenerateForegroundInstanceMaskRequest()) else {
            return []
        }
        let context = CIContext()
        return observation.allInstances.prefix(maxRegions).compactMap { instance in
            guard
                let buffer = try? observation.generateMaskedImage(
                    for: IndexSet(integer: instance), imageFrom: handler, croppedToInstancesExtent: true)
            else { return nil }
            let crop = CIImage(cvPixelBuffer: buffer)
            return context.createCGImage(crop, from: crop.extent)
        }
    }
}
