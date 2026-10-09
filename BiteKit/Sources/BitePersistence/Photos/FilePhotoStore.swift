import BiteDomain
import CoreGraphics
import Foundation

/// Errors thrown while storing photos.
public enum PhotoStoreError: Error, Equatable {
    /// The data is not an image ImageIO can decode.
    case unreadableImage
    /// The image could not be encoded.
    case encodingFailed
    /// The original file for a photo no longer exists.
    case originalMissing
}

/// The live ``PhotoStoring`` implementation: photos as files, never in the database.
///
/// - Originals: `<originals>/<mealID>/<photoID>.heic`, longest edge at most 2048 px,
///   metadata (including GPS) stripped. Falls back to JPEG where HEIC encoding is unavailable.
/// - Thumbnails: `<thumbnails>/<photoID>.jpg`, regenerated if the system purges them.
public actor FilePhotoStore: PhotoStoring {
    /// Where originals and thumbnails are written.
    public struct Directories: Sendable {
        /// Folder for originals; must be backed up and never purged.
        public let originals: URL
        /// Folder for thumbnails; may be purged by the system.
        public let thumbnails: URL

        /// Creates custom directories, for example a temporary folder in tests.
        public init(originals: URL, thumbnails: URL) {
            self.originals = originals
            self.thumbnails = thumbnails
        }

        /// `Application Support/Photos` and `Caches/Thumbnails`.
        public static var standard: Directories {
            Directories(
                originals: URL.applicationSupportDirectory.appending(path: "Photos", directoryHint: .isDirectory),
                thumbnails: URL.cachesDirectory.appending(path: "Thumbnails", directoryHint: .isDirectory)
            )
        }
    }

    static let originalMaxPixelSize = 2048
    static let thumbnailMaxPixelSize = 600
    private static let originalQuality = 0.8
    private static let thumbnailQuality = 0.75
    private static let writeOptions: Data.WritingOptions = [
        .atomic, .completeFileProtectionUntilFirstUserAuthentication,
    ]

    private let directories: Directories
    private let now: @Sendable () -> Date

    /// Creates a photo store.
    public init(directories: Directories = .standard, now: @escaping @Sendable () -> Date = { .now }) {
        self.directories = directories
        self.now = now
    }

    // MARK: PhotoStoring

    /// Downscales `imageData`, strips its metadata, writes the original and a thumbnail.
    public func save(_ imageData: Data, mealID: Meal.ID, role: PhotoRole) throws -> MealPhoto {
        let image = try ImageProcessing.downsample(imageData, maxPixelSize: Self.originalMaxPixelSize)
        let (data, format) = try encodeOriginal(image)

        let photoID = UUID()
        let fileName = "\(photoID.uuidString).\(format.fileExtension)"
        let folder = mealFolder(for: mealID)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: folder.appending(path: fileName, directoryHint: .notDirectory), options: Self.writeOptions)

        let photo = MealPhoto(id: photoID, mealID: mealID, fileName: fileName, role: role, createdAt: now())
        try? writeThumbnail(for: photo)
        return photo
    }

    /// The thumbnail's location, regenerating it from the original if the system purged it.
    public func thumbnailURL(for photo: MealPhoto) throws -> URL {
        let url = thumbnailFile(for: photo.id.uuidString)
        if FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            return url
        }
        try writeThumbnail(for: photo)
        return url
    }

    /// The original's location.
    public func imageURL(for photo: MealPhoto) throws -> URL {
        let url = originalURL(for: photo)
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else {
            throw PhotoStoreError.originalMissing
        }
        return url
    }

    /// Deletes one photo's original and thumbnail.
    public func deletePhoto(_ photo: MealPhoto) throws {
        for url in [originalURL(for: photo), thumbnailFile(for: photo.id.uuidString)]
        where FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            try FileManager.default.removeItem(at: url)
        }
    }

    /// Deletes the meal's folder of originals and the matching thumbnails.
    public func deletePhotos(for mealID: Meal.ID) throws {
        try removeMealFolder(mealFolder(for: mealID))
    }

    /// Deletes meal folders not in `mealIDs`, then thumbnails without an original.
    public func removeOrphans(keeping mealIDs: Set<Meal.ID>) throws {
        let keptNames = Set(mealIDs.map(\.uuidString))
        for folder in try contents(of: directories.originals) where !keptNames.contains(folder.lastPathComponent) {
            try removeMealFolder(folder)
        }

        let livePhotoIDs = try Set(
            contents(of: directories.originals).flatMap { try contents(of: $0) }.map(\.photoID)
        )
        for thumbnail in try contents(of: directories.thumbnails) where !livePhotoIDs.contains(thumbnail.photoID) {
            try FileManager.default.removeItem(at: thumbnail)
        }
    }

    // MARK: Paths

    /// The full location of a photo's original file.
    public func originalURL(for photo: MealPhoto) -> URL {
        mealFolder(for: photo.mealID).appending(path: photo.fileName, directoryHint: .notDirectory)
    }

    private func mealFolder(for mealID: Meal.ID) -> URL {
        directories.originals.appending(path: mealID.uuidString, directoryHint: .isDirectory)
    }

    private func thumbnailFile(for photoID: String) -> URL {
        directories.thumbnails.appending(path: "\(photoID).jpg", directoryHint: .notDirectory)
    }

    // MARK: Files

    private func encodeOriginal(_ image: CGImage) throws -> (Data, ImageProcessing.Format) {
        if let heic = try? ImageProcessing.encode(image, as: .heic, quality: Self.originalQuality) {
            return (heic, .heic)
        }
        return (try ImageProcessing.encode(image, as: .jpeg, quality: Self.originalQuality), .jpeg)
    }

    private func writeThumbnail(for photo: MealPhoto) throws {
        let original = originalURL(for: photo)
        guard FileManager.default.fileExists(atPath: original.path(percentEncoded: false)) else {
            throw PhotoStoreError.originalMissing
        }
        let image = try ImageProcessing.downsample(contentsOf: original, maxPixelSize: Self.thumbnailMaxPixelSize)
        let data = try ImageProcessing.encode(image, as: .jpeg, quality: Self.thumbnailQuality)
        try FileManager.default.createDirectory(at: directories.thumbnails, withIntermediateDirectories: true)
        try data.write(to: thumbnailFile(for: photo.id.uuidString), options: Self.writeOptions)
    }

    private func removeMealFolder(_ folder: URL) throws {
        for file in try contents(of: folder) {
            try? FileManager.default.removeItem(at: thumbnailFile(for: file.photoID))
        }
        if FileManager.default.fileExists(atPath: folder.path(percentEncoded: false)) {
            try FileManager.default.removeItem(at: folder)
        }
    }

    private func contents(of folder: URL) throws -> [URL] {
        guard FileManager.default.fileExists(atPath: folder.path(percentEncoded: false)) else {
            return []
        }
        return try FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
    }
}

extension URL {
    /// The file name without extension, which is the photo's UUID string.
    fileprivate var photoID: String {
        deletingPathExtension().lastPathComponent
    }
}
