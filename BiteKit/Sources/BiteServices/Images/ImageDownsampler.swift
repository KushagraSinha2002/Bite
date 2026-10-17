import BiteDomain
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Prepares captured or picked photos for a draft.
///
/// Photos are scaled so the longest edge is at most 2048 px, re-encoded as JPEG without
/// metadata (so no location leaves the device in a draft), and their capture time is read
/// from EXIF first.
public enum ImageDownsampler {
    /// The longest edge of a draft photo, in pixels.
    public static let maxPixelSize = 2048

    /// A draft photo from camera or library data.
    ///
    /// Throws ``AnalysisError/imageUnreadable`` when the data isn't an image.
    public static func draftPhoto(from data: Data, role: PhotoRole = .primary) throws(AnalysisError) -> DraftPhoto {
        let source = try imageSource(data)
        let image = try thumbnail(of: source, maxPixelSize: maxPixelSize)
        let output = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil)
        else {
            throw .imageUnreadable
        }
        CGImageDestinationAddImage(
            destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw .imageUnreadable
        }
        return DraftPhoto(data: output as Data, capturedAt: captureDate(of: source), role: role)
    }

    /// The image in `data`, upright, with its longest edge at most `maxPixelSize`.
    ///
    /// Throws ``AnalysisError/imageUnreadable`` when the data isn't an image.
    public static func cgImage(from data: Data, maxPixelSize: Int) throws(AnalysisError) -> CGImage {
        try thumbnail(of: imageSource(data), maxPixelSize: maxPixelSize)
    }

    /// JPEG bytes of `image`, without metadata.
    ///
    /// Throws ``AnalysisError/imageUnreadable`` when encoding fails.
    public static func jpegData(from image: CGImage, quality: Double = 0.85) throws(AnalysisError) -> Data {
        let output = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil)
        else {
            throw .imageUnreadable
        }
        CGImageDestinationAddImage(
            destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw .imageUnreadable
        }
        return output as Data
    }

    private static func imageSource(_ data: Data) throws(AnalysisError) -> CGImageSource {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0 else {
            throw .imageUnreadable
        }
        return source
    }

    private static func thumbnail(of source: CGImageSource, maxPixelSize: Int) throws(AnalysisError) -> CGImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw .imageUnreadable
        }
        return image
    }

    /// When the photo was taken, from EXIF `DateTimeOriginal` and its offset, or `nil`.
    ///
    /// Without an offset the time is read in the current time zone, as the camera showed it.
    static func captureDate(of source: CGImageSource) -> Date? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return nil
        }
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
        let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        guard
            let stamp = exif?[kCGImagePropertyExifDateTimeOriginal] as? String ?? tiff?[kCGImagePropertyTIFFDateTime]
                as? String
        else {
            return nil
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        if let offset = exif?[kCGImagePropertyExifOffsetTimeOriginal] as? String {
            formatter.dateFormat = "yyyy:MM:dd HH:mm:ssXXXXX"
            return formatter.date(from: stamp + offset)
        }
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        formatter.timeZone = .current
        return formatter.date(from: stamp)
    }
}
