import BiteDomain
import Foundation
import ImageIO
import Testing

@testable import BitePersistence

struct FilePhotoStoreTests {
    private let temporary: TemporaryDirectory
    private let store: FilePhotoStore

    init() throws {
        temporary = try TemporaryDirectory()
        store = FilePhotoStore(directories: temporary.photoDirectories)
    }

    @Test func savedPhotoHasNoLocationOrExifComment() async throws {
        let input = try TestImage.jpeg(width: 640, height: 480, withLocation: true)
        #expect(try TestImage.properties(of: input)[kCGImagePropertyGPSDictionary] != nil)

        let photo = try await store.save(input, mealID: UUID(), role: .primary)
        let properties = try TestImage.properties(at: await store.originalURL(for: photo))

        #expect(properties[kCGImagePropertyGPSDictionary] == nil)
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
        #expect(exif?[kCGImagePropertyExifUserComment] == nil)
    }

    @Test func largePhotoIsDownscaledTo2048() async throws {
        let input = try TestImage.jpeg(width: 4000, height: 3000)

        let photo = try await store.save(input, mealID: UUID(), role: .primary)
        let properties = try TestImage.properties(at: await store.originalURL(for: photo))

        #expect(properties[kCGImagePropertyPixelWidth] as? Int == 2048)
        #expect(properties[kCGImagePropertyPixelHeight] as? Int == 1536)
    }

    @Test func photoIsStoredUnderItsMealFolder() async throws {
        let mealID = UUID()
        let photo = try await store.save(try TestImage.jpeg(width: 100, height: 100), mealID: mealID, role: .additional)

        let url = await store.originalURL(for: photo)
        #expect(photo.mealID == mealID)
        #expect(photo.role == .additional)
        #expect(url.deletingLastPathComponent().lastPathComponent == mealID.uuidString)
        #expect(photo.fileName.hasPrefix(photo.id.uuidString))
        #expect(FileManager.default.exists(url))
    }

    @Test func unreadableDataThrows() async {
        await #expect(throws: PhotoStoreError.unreadableImage) {
            try await store.save(Data("not an image".utf8), mealID: UUID(), role: .primary)
        }
    }

    @Test func thumbnailIsSmallAndRegeneratedAfterPurge() async throws {
        let photo = try await store.save(try TestImage.jpeg(width: 3000, height: 2000), mealID: UUID(), role: .primary)

        let url = try await store.thumbnailURL(for: photo)
        let properties = try TestImage.properties(at: url)
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == FilePhotoStore.thumbnailMaxPixelSize)

        try FileManager.default.removeItem(at: url)
        let regenerated = try await store.thumbnailURL(for: photo)
        #expect(regenerated == url)
        #expect(FileManager.default.exists(url))
    }

    @Test func thumbnailOfMissingOriginalThrows() async throws {
        let photo = MealPhoto(mealID: UUID(), fileName: "missing.heic", role: .primary)
        await #expect(throws: PhotoStoreError.originalMissing) {
            try await store.thumbnailURL(for: photo)
        }
    }

    @Test func deletePhotosRemovesOriginalsAndThumbnails() async throws {
        let mealID = UUID()
        let photo = try await store.save(try TestImage.jpeg(width: 200, height: 200), mealID: mealID, role: .primary)
        let original = await store.originalURL(for: photo)
        let thumbnail = try await store.thumbnailURL(for: photo)

        try await store.deletePhotos(for: mealID)

        #expect(!FileManager.default.exists(original))
        #expect(!FileManager.default.exists(original.deletingLastPathComponent()))
        #expect(!FileManager.default.exists(thumbnail))
        try await store.deletePhotos(for: mealID)
    }

    @Test func removeOrphansKeepsOnlyListedMeals() async throws {
        let keptMeal = UUID()
        let orphanMeal = UUID()
        let kept = try await store.save(try TestImage.jpeg(width: 200, height: 200), mealID: keptMeal, role: .primary)
        let orphan = try await store.save(
            try TestImage.jpeg(width: 200, height: 200), mealID: orphanMeal, role: .primary)
        let orphanThumbnail = try await store.thumbnailURL(for: orphan)

        try await store.removeOrphans(keeping: [keptMeal])

        #expect(FileManager.default.exists(await store.originalURL(for: kept)))
        #expect(FileManager.default.exists(try await store.thumbnailURL(for: kept)))
        #expect(!FileManager.default.exists(await store.originalURL(for: orphan)))
        #expect(!FileManager.default.exists(orphanThumbnail))
    }
}
