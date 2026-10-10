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

/// Stores weighed benchmark meals for the Debug benchmark screen.
public protocol BenchmarkStoring: Sendable {
    /// Every stored meal, oldest first.
    func meals() throws -> [BenchmarkMeal]
    /// Writes `meal` and its photo files (file name to data), replacing an earlier version.
    func save(_ meal: BenchmarkMeal, photos: [String: Data]) throws
    /// Deletes a meal and its photos.
    func delete(_ mealID: BenchmarkMeal.ID) throws
    /// Writes `manifest.json`, listing every meal record, and returns its location.
    func writeManifest() throws -> URL
}

/// Runs a recognizer variant over the stored benchmark on this device, for latency and for
/// variants the simulator can't run.
public protocol BenchmarkRunning: Sendable {
    /// The variant names, for example "v1-fm-vision".
    var variants: [String] { get }
    /// Runs `variant` on every meal's `angle` photo, calling `progress` with meals done and
    /// total. Saves the report, labelled with `device`, next to the meals and returns it as
    /// Markdown.
    func run(
        variant: String, angle: BenchmarkMeal.Angle, device: String,
        progress: @escaping @Sendable (Int, Int) -> Void
    ) async throws -> String
}
