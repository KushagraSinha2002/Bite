import BiteDomain
import CoreGraphics
import CoreImage
import CoreVideo
import Foundation
import Vision

/// Finds separate foreground objects in a meal photo (plates, bowls, cups, pieces) and crops
/// each one, so a classifier can name them separately.
public enum RegionFinder {
    /// The most regions returned, largest instances first in Vision's order.
    public static let maxRegions = 6

    /// One foreground instance.
    public struct Region: Sendable {
        /// The photo cropped and masked to the instance.
        public var image: CGImage
        /// Where the instance is in the photo.
        public var box: DraftRecognition.Box
    }

    /// Each foreground instance in `image`. Empty when Vision finds no foreground or fails.
    public static func regions(of image: CGImage) async -> [Region] {
        let handler = ImageRequestHandler(image)
        guard let observation = try? await handler.perform(GenerateForegroundInstanceMaskRequest()) else {
            return []
        }
        let context = CIContext()
        return observation.allInstances.prefix(maxRegions).compactMap { instance in
            let instances = IndexSet(integer: instance)
            guard
                let buffer = try? observation.generateMaskedImage(
                    for: instances, imageFrom: handler, croppedToInstancesExtent: true),
                let mask = try? observation.generateMask(for: instances),
                let box = box(of: mask)
            else { return nil }
            let crop = CIImage(cvPixelBuffer: buffer)
            return context.createCGImage(crop, from: crop.extent).map { Region(image: $0, box: box) }
        }
    }

    /// The bounds of the mask's set pixels, as a fraction of the mask.
    static func box(of mask: CVPixelBuffer) -> DraftRecognition.Box? {
        CVPixelBufferLockBaseAddress(mask, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(mask) else { return nil }
        let width = CVPixelBufferGetWidth(mask)
        let height = CVPixelBufferGetHeight(mask)
        let rowBytes = CVPixelBufferGetBytesPerRow(mask)
        let isFloat = CVPixelBufferGetPixelFormatType(mask) == kCVPixelFormatType_OneComponent32Float
        var (minX, minY, maxX, maxY) = (width, height, -1, -1)
        for row in 0..<height {
            let line = base.advanced(by: row * rowBytes)
            for column in 0..<width {
                let isSet =
                    isFloat
                    ? line.load(fromByteOffset: column * 4, as: Float.self) > 0.5
                    : line.load(fromByteOffset: column, as: UInt8.self) > 127
                guard isSet else { continue }
                (minX, minY) = (min(minX, column), min(minY, row))
                (maxX, maxY) = (max(maxX, column), max(maxY, row))
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        return DraftRecognition.Box(
            x: Double(minX) / Double(width), y: Double(minY) / Double(height),
            width: Double(maxX - minX + 1) / Double(width), height: Double(maxY - minY + 1) / Double(height))
    }
}
