import BiteDomain
import Foundation

/// Benchmark meals stored as folders under one root, as the capture screen writes them.
///
/// Each meal lives in its own folder: `meal.json` plus the photos it names.
public struct BenchmarkLibrary: BenchmarkStoring {
    /// The folder holding one sub-folder per meal.
    public let root: URL

    /// Creates a library rooted at `root`.
    public init(root: URL) {
        self.root = root
    }

    /// The meal file inside each meal folder.
    public static let mealFileName = "meal.json"

    /// The folder a meal's files are in.
    public func folder(for mealID: BenchmarkMeal.ID) -> URL {
        root.appending(path: mealID.uuidString, directoryHint: .isDirectory)
    }

    /// Every meal in the library, oldest first, with its folder.
    public func mealFolders() throws -> [(meal: BenchmarkMeal, folder: URL)] {
        let manager = FileManager.default
        guard manager.fileExists(atPath: root.path(percentEncoded: false)) else { return [] }
        let folders = try manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
        return folders.compactMap { folder in
            let file = folder.appending(path: Self.mealFileName)
            guard let data = try? Data(contentsOf: file),
                let meal = try? Self.decoder.decode(BenchmarkMeal.self, from: data)
            else { return nil }
            return (meal, folder)
        }
        .sorted { $0.meal.capturedAt < $1.meal.capturedAt }
    }

    /// Every meal with a photo at `angle`, oldest first, with that photo's file.
    public func photos(at angle: BenchmarkMeal.Angle) throws -> [(meal: BenchmarkMeal, photo: URL)] {
        try mealFolders().compactMap { meal, folder in
            meal.photos.first { $0.angle == angle }.map { (meal, folder.appending(path: $0.file)) }
        }
    }

    /// Every meal in the library, oldest first.
    public func meals() throws -> [BenchmarkMeal] {
        try mealFolders().map(\.meal)
    }

    /// Writes `meal` and its photo files, replacing an earlier version of the same meal.
    public func save(_ meal: BenchmarkMeal, photos: [String: Data]) throws {
        let folder = folder(for: meal.id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (file, data) in photos {
            try data.write(to: folder.appending(path: file), options: .atomic)
        }
        try Self.encoder.encode(meal).write(to: folder.appending(path: Self.mealFileName), options: .atomic)
    }

    /// Deletes a meal folder.
    public func delete(_ mealID: BenchmarkMeal.ID) throws {
        try FileManager.default.removeItem(at: folder(for: mealID))
    }

    /// Writes `manifest.json` at the root, listing every meal record, for the committed copy.
    public func writeManifest() throws -> URL {
        let url = root.appending(path: "manifest.json")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Self.encoder.encode(meals()).write(to: url, options: .atomic)
        return url
    }

    /// Pretty, sorted and ISO 8601 dated, so manifests diff cleanly.
    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    /// Reads what ``encoder`` writes.
    public static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
