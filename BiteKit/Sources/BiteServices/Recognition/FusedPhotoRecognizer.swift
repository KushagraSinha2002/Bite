import BiteDomain
import CoreGraphics
import Foundation

/// ADR-009 V2: the Foundation Model names foods, counts and containers; a classifier (CLIP)
/// checks each name against the photo's regions and adds a confident food the model missed.
public struct FusedPhotoRecognizer: PhotoRecognizing {
    /// How much CLIP's agreement counts in a named food's score.
    static let agreementWeight = 0.4
    /// CLIP must be this sure before adding a food the model didn't name.
    static let additionThreshold = 0.6
    /// A region is where a named food is when CLIP gives the food at least this there.
    static let placementThreshold = 0.15

    private let reader: any PhotoRecognizing
    private let classifier: any FoodImageClassifying

    /// Creates a recognizer that fuses `reader` with `classifier`.
    public init(reader: any PhotoRecognizing, classifier: any FoodImageClassifying) {
        self.reader = reader
        self.classifier = classifier
    }

    /// The model's foods in `image`, scored with CLIP's agreement, plus CLIP's confident additions.
    public func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] {
        async let regions = clipRegions(of: image)
        let named = try await reader.recognize(image)
        return Self.fuse(named: named, regions: await regions)
    }

    /// One region's CLIP result.
    struct Region {
        /// Probability by food id.
        var probabilities: [String: Double]
        /// The most likely food.
        var top: (food: Food, probability: Double)?
        /// Where the region is; `nil` for the whole photo.
        var box: DraftRecognition.Box?
    }

    /// Each region's food probabilities, the whole photo counting as one region.
    private func clipRegions(of image: CGImage) async -> [Region] {
        let found = await RegionFinder.regions(of: image)
        var regions: [Region] = []
        for (crop, box) in [(image, nil)] + found.map({ ($0.image, Optional($0.box)) }) {
            guard let probabilities = try? await classifier.probabilities(for: crop) else { continue }
            regions.append(
                Region(
                    probabilities: Dictionary(
                        probabilities.map { ($0.food.id, $0.probability) }, uniquingKeysWith: max),
                    top: probabilities.first, box: box))
        }
        return regions
    }

    static func fuse(named: [RecognizedFood], regions: [Region]) -> [RecognizedFood] {
        let placed = regions.filter { $0.box != nil }
        var fused = named.map { food in
            var food = food
            let agreement = regions.map { $0.probabilities[food.food.id] ?? 0 }.max() ?? 0
            food.identityScore = (1 - agreementWeight) * food.identityScore + agreementWeight * agreement
            let place = placed.max { ($0.probabilities[food.food.id] ?? 0) < ($1.probabilities[food.food.id] ?? 0) }
            if let place, place.probabilities[food.food.id] ?? 0 >= placementThreshold {
                food.region = place.box
            }
            return food
        }
        var seen = Set(named.map(\.food.id))
        for region in regions {
            guard let (food, probability) = region.top, probability >= additionThreshold,
                seen.insert(food.id).inserted
            else { continue }
            fused.append(
                RecognizedFood(
                    food: food, servings: 1, serving: food.typicalServing, portionSource: .typical,
                    identityScore: (1 - agreementWeight) * probability, recognizer: .clip, region: region.box))
        }
        return fused
    }
}
