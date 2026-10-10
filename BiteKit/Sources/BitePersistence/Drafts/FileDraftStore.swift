import BiteDomain
import Foundation

/// The live ``DraftStoring`` implementation: one draft as JSON plus its photo files.
///
/// Layout under the folder (default `Application Support/Drafts`):
/// - `draft.json`: the meal, facts, flags, recognition regions, photo metadata and the time it
///   was stored.
/// - `<photoID>.photo`: each new photo's image data.
///
/// Files use complete file protection: a draft is only needed while the app is in use.
public actor FileDraftStore: DraftStoring {
    private struct Document: Codable {
        struct Photo: Codable {
            let id: UUID
            let capturedAt: Date?
            let role: PhotoRole
        }

        let meal: Meal
        let photos: [Photo]
        let isTimeFromPhoto: Bool
        let facts: [UUID: NutritionFacts]
        /// Missing from drafts stored before Phase 2.
        let recognition: DraftRecognition?
        let savedAt: Date
    }

    private static let documentName = "draft.json"
    private static let writeOptions: Data.WritingOptions = [.atomic, .completeFileProtection]

    private let folder: URL
    private let now: @Sendable () -> Date

    /// Creates a draft store.
    ///
    /// - Parameters:
    ///   - folder: Where the draft is kept; a temporary folder in tests.
    ///   - now: The clock used for ``StoredDraft/savedAt``.
    public init(
        folder: URL = URL.applicationSupportDirectory.appending(path: "Drafts", directoryHint: .isDirectory),
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.folder = folder
        self.now = now
    }

    /// Replaces the stored draft, writing photos first so the JSON never points at missing files.
    public func saveDraft(_ draft: MealDraft) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for photo in draft.newPhotos {
            try photo.data.write(to: photoFile(photo.id), options: Self.writeOptions)
        }
        let document = Document(
            meal: draft.meal,
            photos: draft.newPhotos.map { Document.Photo(id: $0.id, capturedAt: $0.capturedAt, role: $0.role) },
            isTimeFromPhoto: draft.isTimeFromPhoto,
            facts: draft.facts,
            recognition: draft.recognition,
            savedAt: now()
        )
        try JSONEncoder().encode(document).write(to: documentFile, options: Self.writeOptions)
        try removePhotos(except: Set(draft.newPhotos.map(\.id)))
    }

    /// The stored draft. A draft whose JSON or photos can't be read is cleared and `nil` returned.
    public func loadDraft() throws -> StoredDraft? {
        guard FileManager.default.fileExists(atPath: documentFile.path(percentEncoded: false)) else {
            return nil
        }
        do {
            let document = try JSONDecoder().decode(Document.self, from: Data(contentsOf: documentFile))
            let photos = try document.photos.map { photo in
                DraftPhoto(
                    id: photo.id,
                    data: try Data(contentsOf: photoFile(photo.id)),
                    capturedAt: photo.capturedAt,
                    role: photo.role
                )
            }
            let draft = MealDraft(
                meal: document.meal,
                newPhotos: photos,
                isTimeFromPhoto: document.isTimeFromPhoto,
                facts: document.facts,
                recognition: document.recognition
            )
            return StoredDraft(draft: draft, savedAt: document.savedAt)
        } catch {
            try clearDraft()
            return nil
        }
    }

    /// Removes the draft folder.
    public func clearDraft() throws {
        guard FileManager.default.fileExists(atPath: folder.path(percentEncoded: false)) else { return }
        try FileManager.default.removeItem(at: folder)
    }

    // MARK: Private

    private var documentFile: URL {
        folder.appending(path: Self.documentName, directoryHint: .notDirectory)
    }

    private func photoFile(_ id: UUID) -> URL {
        folder.appending(path: "\(id.uuidString).photo", directoryHint: .notDirectory)
    }

    private func removePhotos(except keptIDs: Set<UUID>) throws {
        let keptNames = Set(keptIDs.map { "\($0.uuidString).photo" })
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        for file in files where file.pathExtension == "photo" && !keptNames.contains(file.lastPathComponent) {
            try FileManager.default.removeItem(at: file)
        }
    }
}
