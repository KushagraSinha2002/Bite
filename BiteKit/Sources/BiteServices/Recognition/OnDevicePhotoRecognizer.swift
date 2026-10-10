import BiteDomain
import CoreGraphics
import Foundation
import FoundationModels
import Synchronization

/// The app's photo recognizer (ADR-009): the on-device Foundation Model, checked by CLIP once
/// its model is ready; CLIP alone when Apple Intelligence is off; otherwise
/// ``AnalysisError/serviceUnavailable``, so the photo is kept without items.
///
/// Availability is checked per photo, because Apple Intelligence can be turned on or off, or
/// still be downloading, while the app runs.
public final class OnDevicePhotoRecognizer: PhotoRecognizing {
    private let model: SystemLanguageModel
    private let reader: FoundationModelsPlateReader?
    private let classifier = Mutex<(any FoodImageClassifying)?>(nil)

    /// Creates the recognizer and starts preparing CLIP from `models` in the background, if
    /// given. Preparing specializes the model for this device, which can take seconds the
    /// first time, so photos taken before it's ready skip CLIP rather than wait.
    public init(catalog: FoodCatalog, models: URL?, model: SystemLanguageModel = .default) {
        self.model = model
        reader = try? FoundationModelsPlateReader(model: model, recognizer: .onDeviceModel, catalog: catalog)
        if let models {
            Task(priority: .utility) { [weak self] in
                guard let classifier = await Self.loadClassifier(from: models, catalog: catalog) else { return }
                self?.classifier.withLock { $0 = classifier }
            }
        }
    }

    /// The foods in `image`, from whichever recognizers can run now.
    public func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] {
        try await current().recognize(image)
    }

    /// Prepares the language model so the first photo is faster.
    public func prewarm() {
        if let reader, FoundationModelsPlateReader.canRead(with: model) {
            reader.prewarm()
        }
    }

    private func current() throws(AnalysisError) -> any PhotoRecognizing {
        let classifier = classifier.withLock { $0 }
        switch (reader, classifier) {
        case (let reader?, let classifier?) where FoundationModelsPlateReader.canRead(with: model):
            return FusedPhotoRecognizer(reader: reader, classifier: classifier)
        case (let reader?, nil) where FoundationModelsPlateReader.canRead(with: model):
            return reader
        case (_, let classifier?):
            return ClassifierPhotoRecognizer(classifier: classifier)
        default:
            throw .serviceUnavailable
        }
    }

    private static func loadClassifier(from models: URL, catalog: FoodCatalog) async -> (any FoodImageClassifying)? {
        #if canImport(CoreAI)
            guard
                FileManager.default.fileExists(
                    atPath: models.appending(path: CLIPFoodClassifier.manifestFileName).path())
            else { return nil }
            return try? await CLIPFoodClassifier.load(from: models, catalog: catalog)
        #else
            return nil
        #endif
    }
}
