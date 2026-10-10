import BiteDomain
import CoreGraphics
import Foundation

/// Gives every catalog food a probability for an image or a crop of it.
public protocol FoodImageClassifying: Sendable {
    /// Every catalog food's probability for `image`, highest first.
    func probabilities(for image: CGImage) async throws -> [(food: Food, probability: Double)]
}

/// ADR-009 V3: each foreground region's top food, or the whole photo's when Vision finds at
/// most one region. Portions are typical servings; a classifier can't count or see containers.
public struct ClassifierPhotoRecognizer: PhotoRecognizing {
    /// A region's top food counts only above this probability.
    public static let minimumProbability = 0.2

    private let classifier: any FoodImageClassifying

    /// Creates a recognizer using `classifier`.
    public init(classifier: any FoodImageClassifying) {
        self.classifier = classifier
    }

    /// The top catalog food of each region in `image`.
    public func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] {
        let regions = await RegionFinder.regions(of: image)
        let crops: [(image: CGImage, box: DraftRecognition.Box?)] =
            regions.count > 1 ? regions.map { ($0.image, $0.box) } : [(image, regions.first?.box)]
        var best: [String: (food: Food, probability: Double, box: DraftRecognition.Box?)] = [:]
        for crop in crops {
            guard let top = try? await classifier.probabilities(for: crop.image).first,
                top.probability >= Self.minimumProbability
            else { continue }
            if top.probability > best[top.food.id]?.probability ?? 0 {
                best[top.food.id] = (top.food, top.probability, crop.box)
            }
        }
        return best.values.sorted { $0.probability > $1.probability }.map { food, probability, box in
            RecognizedFood(
                food: food, servings: 1, serving: food.typicalServing, portionSource: .typical,
                identityScore: probability, recognizer: .clip, region: box)
        }
    }
}

/// Softmax over CLIP similarities between an image embedding and each food's text embedding.
enum CLIPScoring {
    static func softmax(
        embedding: [Float], foods: [(food: Food, embedding: [Float])], logitScale: Float
    ) -> [(food: Food, probability: Double)] {
        let norm = max(sqrt(embedding.reduce(0) { $0 + $1 * $1 }), .leastNonzeroMagnitude)
        let logits = foods.map { _, text in
            Double(logitScale * zip(embedding, text).reduce(0) { $0 + $1.0 * $1.1 } / norm)
        }
        let top = logits.max() ?? 0
        let weights = logits.map { exp($0 - top) }
        let total = weights.reduce(0, +)
        return zip(foods, weights).map { ($0.food, $1 / total) }.sorted { $0.probability > $1.probability }
    }
}

#if canImport(CoreAI)
    import CoreAI

    /// Zero-shot food classification with CLIP ViT-B/32 (MIT licence) on Core AI (ADR-009 V2, V3).
    /// Core AI exists only on devices, not in the simulator SDK.
    ///
    /// The image encoder is a `.aimodel` exported by `scripts/models/export_clip.py`, which also
    /// writes one text embedding per catalog food from "a photo of <name>, a type of food".
    /// Classifying compares the photo's embedding with every food's.
    public struct CLIPFoodClassifier: FoodImageClassifying {
        /// What the export script writes next to the model.
        public struct Manifest: Codable, Sendable {
            /// The `.aimodel` file name in the same folder.
            public var model: String
            /// The inference function to run.
            public var function: String
            /// The image input name; NCHW float32, `imageSize` square, normalised with `mean` and `std`.
            public var input: String
            /// The embedding output name.
            public var output: String
            /// The square input size in pixels.
            public var imageSize: Int
            /// Per-channel RGB mean.
            public var mean: [Float]
            /// Per-channel RGB standard deviation.
            public var std: [Float]
            /// CLIP's learned temperature.
            public var logitScale: Float
            /// Unit-length text embeddings by catalog food id.
            public var embeddings: [String: [Float]]
        }

        /// The manifest file name the export script writes.
        public static let manifestFileName = "clip-food.json"

        private let function: InferenceFunction
        private let manifest: Manifest
        private let foods: [(food: Food, embedding: [Float])]

        /// Loads the exported model in `folder` and specializes it for this device, using Core AI's
        /// cache so later launches are fast.
        public static func load(from folder: URL, catalog: FoodCatalog) async throws -> CLIPFoodClassifier {
            let manifest = try JSONDecoder().decode(
                Manifest.self, from: Data(contentsOf: folder.appending(path: manifestFileName)))
            let model = try await AIModel.specialize(contentsOf: folder.appending(path: manifest.model))
            guard let function = try model.loadFunction(named: manifest.function) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return CLIPFoodClassifier(function: function, manifest: manifest, catalog: catalog)
        }

        init(function: InferenceFunction, manifest: Manifest, catalog: FoodCatalog) {
            self.function = function
            self.manifest = manifest
            foods = catalog.foods.compactMap { food in manifest.embeddings[food.id].map { (food, $0) } }
        }

        /// Every catalog food's probability for `image`, highest first.
        public func probabilities(for image: CGImage) async throws -> [(food: Food, probability: Double)] {
            let pixels = Self.pixels(of: image, size: manifest.imageSize, mean: manifest.mean, std: manifest.std)
            var outputs = try await function.run(
                inputs: [
                    manifest.input: NDArray(scalars: pixels, shape: [1, 3, manifest.imageSize, manifest.imageSize])
                ])
            guard let embedding = outputs.remove(manifest.output)?.ndArray.map(Self.floats) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return CLIPScoring.softmax(embedding: embedding, foods: foods, logitScale: manifest.logitScale)
        }

        /// `image` aspect-filled into a `size` square, as normalised planar RGB.
        static func pixels(of image: CGImage, size: Int, mean: [Float], std: [Float]) -> [Float] {
            var rgba = [UInt8](repeating: 0, count: size * size * 4)
            let scale = CGFloat(size) / CGFloat(min(image.width, image.height))
            let drawn = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
            rgba.withUnsafeMutableBytes { buffer in
                let context = CGContext(
                    data: buffer.baseAddress, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                    space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
                context?.interpolationQuality = .high
                context?.draw(
                    image,
                    in: CGRect(
                        x: (CGFloat(size) - drawn.width) / 2, y: (CGFloat(size) - drawn.height) / 2,
                        width: drawn.width, height: drawn.height))
            }
            let plane = size * size
            var planar = [Float](repeating: 0, count: 3 * plane)
            for index in 0..<plane {
                for channel in 0..<3 {
                    planar[channel * plane + index] =
                        (Float(rgba[index * 4 + channel]) / 255 - mean[channel]) / std[channel]
                }
            }
            return planar
        }

        private static func floats(_ array: NDArray) -> [Float] {
            let count = array.shape.reduce(1, *)
            switch array.scalarType {
            case .float16:
                return array.view(as: Float16.self).withUnsafePointer { pointer, _, _ in
                    UnsafeBufferPointer(start: pointer, count: count).map(Float.init)
                }
            default:
                return array.view(as: Float.self).withUnsafePointer { pointer, _, _ in
                    Array(UnsafeBufferPointer(start: pointer, count: count))
                }
            }
        }
    }
#endif
