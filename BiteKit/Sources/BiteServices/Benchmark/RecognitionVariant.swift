import BiteDomain
import Foundation
import FoundationModels

/// The photo recognizers ADR-009 compares on the benchmark.
public enum RecognitionVariant: String, CaseIterable, Sendable {
    /// Phase 1's behaviour, a floor for every other variant: keeps the photo, names nothing.
    case stub
    /// V1: the on-device Foundation Model reads the photo.
    case fmVision = "v1-fm-vision"
    /// V2: V1 checked and extended by CLIP on Core AI.
    case fmCLIP = "v2-fm-clip"
    /// V3: CLIP on Core AI alone.
    case clip = "v3-clip"
    /// The upper bound: the Private Cloud Compute model reads the photo.
    case pcc

    /// Why a variant can't run here.
    public enum Unavailable: Error, CustomStringConvertible {
        case modelCannotReadImages(RecognitionVariant)
        case needsDevice(RecognitionVariant)
        case missingCLIPModel(URL)

        /// What to do about it.
        public var description: String {
            switch self {
            case .modelCannotReadImages(let variant):
                "\(variant.rawValue): the language model can't read images here (Apple Intelligence off or unsupported)"
            case .needsDevice(let variant):
                "\(variant.rawValue): Core AI runs only on a device, not in the simulator"
            case .missingCLIPModel(let folder):
                "No CLIP model in \(folder.path()); run scripts/models/export_clip.py and copy its output there"
            }
        }
    }

    /// Whether the variant needs the `com.apple.developer.private-cloud-compute` entitlement.
    /// Without it, Foundation Models stops the process instead of throwing.
    public var needsPrivateCloudCompute: Bool {
        self == .pcc
    }

    /// An analyzer for this variant. `models` is the folder with the exported CLIP model.
    public func analyzer(catalog: FoodCatalog, models: URL) async throws -> any MealAnalyzing {
        switch self {
        case .stub:
            return PhotoVariantAnalyzer(analyzer: nil)
        case .fmVision, .pcc:
            return PhotoVariantAnalyzer(analyzer: RecognitionPhotoAnalyzer(recognizer: try reader(catalog: catalog)))
        case .fmCLIP:
            let classifier = try await Self.classifier(for: self, catalog: catalog, models: models)
            let fused = FusedPhotoRecognizer(reader: try Self.fmVision.reader(catalog: catalog), classifier: classifier)
            return PhotoVariantAnalyzer(analyzer: RecognitionPhotoAnalyzer(recognizer: fused))
        case .clip:
            let classifier = try await Self.classifier(for: self, catalog: catalog, models: models)
            return PhotoVariantAnalyzer(
                analyzer: RecognitionPhotoAnalyzer(recognizer: ClassifierPhotoRecognizer(classifier: classifier)))
        }
    }

    private func reader(catalog: FoodCatalog) throws -> FoundationModelsPlateReader {
        let model: any LanguageModel = self == .pcc ? PrivateCloudComputeLanguageModel() : SystemLanguageModel.default
        guard FoundationModelsPlateReader.canRead(with: model) else { throw Unavailable.modelCannotReadImages(self) }
        let recognizer: RecognizedFood.Recognizer = self == .pcc ? .privateCloudCompute : .onDeviceModel
        return try FoundationModelsPlateReader(model: model, recognizer: recognizer, catalog: catalog)
    }

    private static func classifier(
        for variant: RecognitionVariant, catalog: FoodCatalog, models: URL
    ) async throws -> any FoodImageClassifying {
        #if canImport(CoreAI)
            guard
                FileManager.default.fileExists(
                    atPath: models.appending(path: CLIPFoodClassifier.manifestFileName).path())
            else { throw Unavailable.missingCLIPModel(models) }
            return try await CLIPFoodClassifier.load(from: models, catalog: catalog)
        #else
            throw Unavailable.needsDevice(variant)
        #endif
    }
}

/// A variant as a ``MealAnalyzing``; the benchmark only sends photos.
private struct PhotoVariantAnalyzer: MealAnalyzing {
    /// `nil` for the stub.
    let analyzer: RecognitionPhotoAnalyzer?

    func analyze(_ input: MealInput) async throws(AnalysisError) -> MealDraft {
        guard case .photo(let photo, let source) = input else { throw .noFoodDetected }
        guard let analyzer else { return try StubPhotoAnalyzer().draft(for: photo, source: source, now: .now) }
        return try await analyzer.draft(for: photo, source: source, now: .now)
    }
}

extension BenchmarkRow {
    /// Times `analyzer` on one benchmark photo and scores its draft against `reference`.
    /// A photo where nothing is recognised scores as an empty prediction.
    public static func measure(
        _ analyzer: any MealAnalyzing, photo: Data, meal: BenchmarkMeal, reference: MealPrediction,
        catalog: FoodCatalog
    ) async throws(AnalysisError) -> BenchmarkRow {
        let clock = ContinuousClock()
        let start = clock.now
        let draft: MealDraft?
        do {
            draft = try await analyzer.analyze(.photo(DraftPhoto(data: photo), source: .camera))
        } catch .noFoodDetected {
            draft = nil
        }
        let latency = (clock.now - start) / .seconds(1)
        let prediction =
            draft.map { MealPrediction(draft: $0, latency: latency, catalog: catalog) }
            ?? MealPrediction(items: [], calories: nil, latency: latency)
        return BenchmarkRow(
            mealID: meal.id, cuisine: meal.cuisine, prediction: prediction,
            score: BenchmarkScore(prediction: prediction, reference: reference))
    }
}
