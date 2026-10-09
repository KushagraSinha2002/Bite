import CoreGraphics
import Foundation
import ImageIO
import Testing

@testable import BitePersistence

/// A unique temporary folder, removed when the value is deinitialized.
final class TemporaryDirectory {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory.appending(
            path: "BitePersistenceTests-\(UUID().uuidString)",
            directoryHint: .isDirectory
        )
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    var photoDirectories: FilePhotoStore.Directories {
        FilePhotoStore.Directories(
            originals: url.appending(path: "Photos", directoryHint: .isDirectory),
            thumbnails: url.appending(path: "Thumbnails", directoryHint: .isDirectory)
        )
    }
}

enum TestImage {
    /// A solid-colour JPEG, optionally carrying GPS and EXIF metadata.
    static func jpeg(width: Int, height: Int, withLocation: Bool = false) throws -> Data {
        let colorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        context.setFillColor(red: 0.91, green: 0.36, blue: 0.14, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())

        let output = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(output, "public.jpeg" as CFString, 1, nil))
        var properties: [CFString: Any] = [:]
        if withLocation {
            properties[kCGImagePropertyGPSDictionary] = [
                kCGImagePropertyGPSLatitude: 28.6139,
                kCGImagePropertyGPSLatitudeRef: "N",
                kCGImagePropertyGPSLongitude: 77.2090,
                kCGImagePropertyGPSLongitudeRef: "E",
            ]
            properties[kCGImagePropertyExifDictionary] = [kCGImagePropertyExifUserComment: "home kitchen"]
        }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return output as Data
    }

    /// Image properties of the file at `url`.
    static func properties(at url: URL) throws -> [CFString: Any] {
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    }

    /// Image properties of `data`.
    static func properties(of data: Data) throws -> [CFString: Any] {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        return try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    }
}

extension FileManager {
    func exists(_ url: URL) -> Bool {
        fileExists(atPath: url.path(percentEncoded: false))
    }
}
