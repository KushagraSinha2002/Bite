import BiteDomain
import Foundation

/// One weighed meal in the recognition benchmark (PRD REC-9).
///
/// Each meal lives in its own folder: `meal.json` plus the photos it names. Photos from a
/// LiDAR iPhone carry their depth map and camera calibration inside the HEIC file.
public struct BenchmarkMeal: Identifiable, Hashable, Sendable, Codable {
    /// How a photo was taken.
    public enum Angle: String, Sendable, Codable, CaseIterable {
        /// Straight down, the plate filling the frame.
        case top
        /// About 45 degrees, as people usually take food photos.
        case angled
    }

    /// A photo file in the meal's folder.
    public struct Photo: Hashable, Sendable, Codable {
        /// The file name, for example `top.heic`.
        public var file: String
        /// How the photo was taken.
        public var angle: Angle
        /// Whether the file embeds a depth map.
        public var hasDepth: Bool

        /// Creates a photo record.
        public init(file: String, angle: Angle, hasDepth: Bool) {
            self.file = file
            self.angle = angle
            self.hasDepth = hasDepth
        }
    }

    /// One weighed component of the meal.
    public struct Item: Hashable, Sendable, Codable {
        /// What it is, as the person who weighed it would say it.
        public var name: String
        /// The food catalog entry, once matched.
        public var foodID: String?
        /// The weight eaten, in grams (millilitres for drinks are entered as grams).
        public var grams: Double
        /// The number of pieces, for counted foods such as rotis.
        public var count: Double?

        /// Creates an item.
        public init(name: String, foodID: String? = nil, grams: Double, count: Double? = nil) {
            self.name = name
            self.foodID = foodID
            self.grams = grams
            self.count = count
        }
    }

    /// Identity, also the folder name.
    public let id: UUID
    /// When the meal was photographed.
    public var capturedAt: Date
    /// The cuisine group it counts towards.
    public var cuisine: CuisineGroup
    /// Its photos.
    public var photos: [Photo]
    /// The weighed components.
    public var items: [Item]
    /// Anything unusual: lighting, a covered bowl, a shared plate.
    public var notes: String
    /// The device model identifier, for example `iPhone16,2`.
    public var device: String

    /// Creates a benchmark meal.
    public init(
        id: UUID = UUID(),
        capturedAt: Date,
        cuisine: CuisineGroup,
        photos: [Photo] = [],
        items: [Item] = [],
        notes: String = "",
        device: String = ""
    ) {
        self.id = id
        self.capturedAt = capturedAt
        self.cuisine = cuisine
        self.photos = photos
        self.items = items
        self.notes = notes
        self.device = device
    }

    /// Total weighed grams.
    public var totalGrams: Double {
        items.map(\.grams).reduce(0, +)
    }

    /// The reference nutrition: each item's weight times its catalog values, or `nil` when
    /// an item has no catalog match yet.
    public func referenceNutrition(in catalog: [String: Food]) -> Nutrition? {
        var total = Nutrition.zero
        for item in items {
            guard let id = item.foodID, let food = catalog[id] else { return nil }
            total += food.nutrition(amount: food.amount(grams: item.grams))
        }
        return total
    }
}

/// Benchmark meals stored as folders under one root, as the capture screen writes them.
public struct BenchmarkLibrary: Sendable {
    /// The folder holding one sub-folder per meal.
    public let root: URL

    /// Creates a library rooted at `root`.
    public init(root: URL) {
        self.root = root
    }

    /// The meal file inside each meal folder.
    public static let mealFileName = "meal.json"

    /// Every meal in the library, oldest first, with its folder.
    public func meals() throws -> [(meal: BenchmarkMeal, folder: URL)] {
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

    /// Writes `meal` and its photo files, replacing an earlier version of the same meal.
    @discardableResult
    public func save(_ meal: BenchmarkMeal, photos: [String: Data]) throws -> URL {
        let folder = root.appending(path: meal.id.uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (file, data) in photos {
            try data.write(to: folder.appending(path: file), options: .atomic)
        }
        try Self.encoder.encode(meal).write(to: folder.appending(path: Self.mealFileName), options: .atomic)
        return folder
    }

    /// Deletes a meal folder.
    public func delete(_ mealID: BenchmarkMeal.ID) throws {
        try FileManager.default.removeItem(at: root.appending(path: mealID.uuidString, directoryHint: .isDirectory))
    }

    /// Every meal record in one JSON array, for the committed `manifest.json`.
    public func manifest() throws -> Data {
        try Self.encoder.encode(meals().map(\.meal))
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
