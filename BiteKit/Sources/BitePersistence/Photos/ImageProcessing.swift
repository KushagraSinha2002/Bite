import CoreGraphics
import Foundation
import ImageIO

/// Decoding, downscaling and encoding helpers built on ImageIO.
///
/// Re-encoding a freshly drawn `CGImage` drops all source metadata (EXIF, GPS, maker notes).
enum ImageProcessing {
    enum Format {
        case heic
        case jpeg

        var typeIdentifier: CFString {
            switch self {
            case .heic: "public.heic" as CFString
            case .jpeg: "public.jpeg" as CFString
            }
        }

        var fileExtension: String {
            switch self {
            case .heic: "heic"
            case .jpeg: "jpg"
            }
        }
    }

    /// Decodes `data` and scales it so the longest edge is at most `maxPixelSize`,
    /// applying the EXIF orientation.
    static func downsample(_ data: Data, maxPixelSize: Int) throws(PhotoStoreError) -> CGImage {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else {
            throw .unreadableImage
        }
        return try downsample(source, maxPixelSize: maxPixelSize)
    }

    /// Decodes the file at `url` and scales it like ``downsample(_:maxPixelSize:)``.
    static func downsample(contentsOf url: URL, maxPixelSize: Int) throws(PhotoStoreError) -> CGImage {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else {
            throw .unreadableImage
        }
        return try downsample(source, maxPixelSize: maxPixelSize)
    }

    /// Encodes `image` with no metadata other than the compression quality.
    static func encode(_ image: CGImage, as format: Format, quality: Double) throws(PhotoStoreError) -> Data {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, format.typeIdentifier, 1, nil) else {
            throw .encodingFailed
        }
        let properties = [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
        CGImageDestinationAddImage(destination, image, properties)
        guard CGImageDestinationFinalize(destination) else {
            throw .encodingFailed
        }
        return output as Data
    }

    private static func downsample(_ source: CGImageSource, maxPixelSize: Int) throws(PhotoStoreError) -> CGImage {
        guard
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else {
            throw .unreadableImage
        }
        let options =
            [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: min(maxPixelSize, max(width, height)),
            ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else {
            throw .unreadableImage
        }
        return image
    }
}
