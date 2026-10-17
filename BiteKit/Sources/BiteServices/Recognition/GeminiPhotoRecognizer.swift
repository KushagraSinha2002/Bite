import BiteDomain
import CoreGraphics
import Foundation

/// Names foods with Gemini Flash, through Bite's `recognize-meal` Edge Function (ADR-011).
///
/// Catalog matches keep USDA values; unknown foods keep Gemini's per-100 g estimate.
public struct GeminiPhotoRecognizer: PhotoRecognizing {
    /// How sure Gemini says it is, mapped to a raw identity score.
    static let certainty: [String: Double] = ["certain": 0.9, "likely": 0.7, "unsure": 0.4]
    /// Longest edge sent to Gemini, in pixels.
    public static let maxPixelSize = 1024

    /// Where and how to call the Edge Function.
    public struct Configuration: Sendable {
        /// `https://<project>.supabase.co/functions/v1/recognize-meal`.
        public var functionURL: URL
        /// The project's publishable key, sent as `apikey`.
        public var publishableKey: String
        /// Stable per-install id for the daily cap.
        public var installID: String

        /// Creates a configuration.
        public init(functionURL: URL, publishableKey: String, installID: String) {
            self.functionURL = functionURL
            self.publishableKey = publishableKey
            self.installID = installID
        }

        /// The function URL for a Supabase project URL.
        public static func functionURL(projectURL: URL) -> URL {
            projectURL.appending(path: "functions/v1/recognize-meal")
        }
    }

    /// One item Gemini named.
    public struct Item: Hashable, Sendable, Codable {
        /// Gemini's name for the food.
        public var name: String
        /// The closest catalog dish, when Gemini chose one.
        public var catalogName: String?
        /// Piece count, for counted foods.
        public var count: Int?
        /// Serving container, such as katori.
        public var container: String?
        /// Estimated edible grams.
        public var grams: Double?
        /// `certain`, `likely` or `unsure`.
        public var certainty: String
        /// Calories and macros per 100 g.
        public var per100: Nutrition
        /// Cuisine group for ad-hoc foods.
        public var group: CuisineGroup

        /// Creates a Gemini item.
        public init(
            name: String, catalogName: String? = nil, count: Int? = nil, container: String? = nil,
            grams: Double? = nil, certainty: String, per100: Nutrition, group: CuisineGroup
        ) {
            self.name = name
            self.catalogName = catalogName
            self.count = count
            self.container = container
            self.grams = grams
            self.certainty = certainty
            self.per100 = per100
            self.group = group
        }
    }

    /// Gemini's JSON body: a list of items.
    public struct Plate: Hashable, Sendable, Codable {
        /// The foods Gemini named.
        public var items: [Item]
        /// Creates a plate.
        public init(items: [Item]) { self.items = items }
    }

    private let catalog: FoodCatalog
    private let configuration: Configuration
    private let transport: any HTTPTransport
    private let isEnabled: @Sendable () -> Bool

    /// Creates the recognizer. `isEnabled` is read for each photo.
    public init(
        catalog: FoodCatalog, configuration: Configuration, transport: any HTTPTransport = URLSession.shared,
        isEnabled: @escaping @Sendable () -> Bool = { true }
    ) {
        self.catalog = catalog
        self.configuration = configuration
        self.transport = transport
        self.isEnabled = isEnabled
    }

    /// The foods in `image`. Throws ``AnalysisError/serviceUnavailable`` when Gemini is off.
    public func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] {
        guard isEnabled() else { throw .serviceUnavailable }
        let jpeg = try ImageDownsampler.jpegData(from: image)
        var request = URLRequest(url: configuration.functionURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(configuration.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue(configuration.installID, forHTTPHeaderField: "X-Bite-Install")
        request.httpBody = try encode(jpeg)
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport.send(request)
        } catch let error as URLError {
            throw Self.analysisError(for: error)
        } catch is CancellationError {
            throw .cancelled
        } catch {
            throw .serviceUnavailable
        }
        try checkCancellation()
        switch response.statusCode {
        case 200:
            break
        case 401:
            throw .serviceUnavailable
        case 429:
            throw .dailyLimitReached
        default:
            throw .serviceUnavailable
        }
        let plate: Plate
        do {
            plate = try JSONDecoder().decode(Plate.self, from: data)
        } catch {
            throw .serviceUnavailable
        }
        let foods = Self.foods(in: plate, catalog: catalog)
        guard !foods.isEmpty else { throw .noFoodDetected }
        return foods
    }

    /// Catalog foods and ad-hoc Gemini foods from `plate`.
    public static func foods(in plate: Plate, catalog: FoodCatalog) -> [RecognizedFood] {
        var seen: Set<String> = []
        return plate.items.compactMap { item in
            let spoken = [item.catalogName, Optional(item.name)].compactMap { $0 }
                .first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            guard let spoken else { return nil }
            let score = certainty[item.certainty] ?? 0.4
            if let match = catalog.match(spoken), seen.insert(match.food.id).inserted {
                return catalogFood(match.food, item: item, score: score, kind: match.kind)
            }
            let food = adHocFood(named: spoken, item: item)
            guard seen.insert(food.id).inserted else { return nil }
            return RecognizedFood(
                food: food, servings: 1, serving: food.typicalServing, portionSource: .typical,
                identityScore: score, recognizer: .gemini, isCatalogFood: false)
        }
    }

    static func analysisError(for error: URLError) -> AnalysisError {
        switch error.code {
        case .cancelled: .cancelled
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed: .offline
        default: .serviceUnavailable
        }
    }

    private static func catalogFood(
        _ food: Food, item: Item, score: Double, kind: FoodCatalog.MatchKind
    ) -> RecognizedFood {
        let grams = item.grams.flatMap { $0 > 0 ? $0 : nil }
        let counted = food.isCounted && (item.count ?? 0) > 0
        let portion: (servings: Double, serving: Food.Serving, source: RecognizedFood.PortionSource)
        if counted {
            portion = PortionEstimator.estimate(
                food: food, count: item.count, container: item.container, size: nil)
        } else if let grams {
            let servings = (grams / max(food.typicalServing.amount, 1) * 4).rounded() / 4
            portion = (max(servings, 0.25), food.typicalServing, .typical)
        } else {
            portion = PortionEstimator.estimate(
                food: food, count: item.count, container: item.container, size: nil)
        }
        let identity = score * (kind == .exact ? 1 : 0.8)
        return RecognizedFood(
            food: food, servings: portion.servings, serving: portion.serving, portionSource: portion.source,
            identityScore: identity, recognizer: .gemini)
    }

    private static func adHocFood(named name: String, item: Item) -> Food {
        let grams = max(item.grams ?? 100, 1)
        let slug = FoodCatalog.normalized(name).replacingOccurrences(of: " ", with: "-")
        return Food(
            id: "ai-\(slug.isEmpty ? UUID().uuidString : slug)",
            name: name,
            group: item.group,
            per100: item.per100,
            servings: [Food.Serving(label: "1 serving", amount: grams)],
            source: "Gemini estimate"
        )
    }

    private func encode(_ jpeg: Data) throws(AnalysisError) -> Data {
        struct Body: Encodable {
            var image: String
            var catalogNames: [String]
        }
        do {
            return try JSONEncoder().encode(
                Body(image: jpeg.base64EncodedString(), catalogNames: catalog.foods.map(\.name)))
        } catch is CancellationError {
            throw .cancelled
        } catch {
            throw .imageUnreadable
        }
    }

    private func checkCancellation() throws(AnalysisError) {
        if Task.isCancelled { throw .cancelled }
    }
}
