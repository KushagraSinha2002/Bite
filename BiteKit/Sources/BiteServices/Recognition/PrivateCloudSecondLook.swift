import BiteDomain
import CoreGraphics
import FoundationModels

/// A second look at a photo the device is unsure about, from a larger model off the device.
public protocol SecondLooking: Sendable {
    /// What the larger model names in `image`, or why it couldn't look.
    func secondLook(at image: CGImage) async -> SecondLookResult
}

/// The outcome of a ``SecondLooking`` request.
public enum SecondLookResult: Sendable {
    /// The catalog foods it named, with counts; other portions are typical servings.
    case foods([RecognizedFood])
    /// Today's limit is reached.
    case limitReached
    /// It didn't look: the user hasn't opted in, the device is offline, or the service failed.
    case unavailable
}

/// Private Cloud Compute's second look (ADR-009): only after the user opts in, and only
/// names and counts.
///
/// Create one only in builds with the Private Cloud Compute entitlement. Without it,
/// Foundation Models stops the process instead of throwing.
public struct PrivateCloudSecondLook: SecondLooking {
    private let catalog: FoodCatalog
    private let isOptedIn: @Sendable () -> Bool

    /// Creates the second look; `isOptedIn` is read for each photo, so the setting applies at once.
    public init(catalog: FoodCatalog, isOptedIn: @escaping @Sendable () -> Bool) {
        self.catalog = catalog
        self.isOptedIn = isOptedIn
    }

    /// What Private Cloud Compute names in `image`.
    public func secondLook(at image: CGImage) async -> SecondLookResult {
        guard isOptedIn() else { return .unavailable }
        let model = PrivateCloudComputeLanguageModel()
        guard model.isAvailable, FoundationModelsPlateReader.canRead(with: model) else { return .unavailable }
        guard !model.quotaUsage.isLimitReached else { return .limitReached }
        do {
            let reader = try FoundationModelsPlateReader(
                model: model, recognizer: .privateCloudCompute, catalog: catalog, namesAndCountsOnly: true)
            return .foods(try await reader.read(image))
        } catch {
            if case .quotaLimitReached = error as? PrivateCloudComputeLanguageModel.Error { return .limitReached }
            return .unavailable
        }
    }
}
