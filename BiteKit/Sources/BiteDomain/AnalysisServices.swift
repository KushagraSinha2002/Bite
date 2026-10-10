import Foundation

/// Turns what the user captured into a draft meal (ARCHITECTURE §5).
///
/// Phase 1's implementation is manual-first: it never invents numbers. Phase 2 adds
/// on-device recognition behind the same protocol.
public protocol MealAnalyzing: Sendable {
    /// Analyses `input`. Cancelling the calling task throws ``AnalysisError/cancelled``.
    func analyze(_ input: MealInput) async throws(AnalysisError) -> MealDraft
    /// Gets ready for a photo, for example when the camera opens, so analysing it is faster.
    func prewarm()
}

extension MealAnalyzing {
    /// Does nothing: most analyzers have nothing to prepare.
    public func prewarm() {}
}

/// A packaged product found in a database.
public struct ProductRecord: Hashable, Sendable {
    /// The product's barcode.
    public var barcode: Barcode
    /// The product name, for example "Parle-G Gold".
    public var name: String
    /// The brand, if known.
    public var brand: String?
    /// The product's nutrition facts.
    public var facts: NutritionFacts

    /// Creates a product record.
    public init(barcode: Barcode, name: String, brand: String? = nil, facts: NutritionFacts) {
        self.barcode = barcode
        self.name = name
        self.brand = brand
        self.facts = facts
    }

    /// The name shown on an item: the brand followed by the product name, without repeating it.
    public var displayName: String {
        guard let brand, !brand.isEmpty, !name.localizedCaseInsensitiveContains(brand) else { return name }
        return "\(brand) \(name)"
    }
}

/// Looks up packaged products by barcode (PRD CAP-5, ADR-007).
public protocol ProductLookup: Sendable {
    /// The product for `barcode`.
    ///
    /// Throws ``AnalysisError/productNotFound``, ``AnalysisError/offline``,
    /// ``AnalysisError/serviceUnavailable`` or ``AnalysisError/cancelled``.
    func product(for barcode: Barcode) async throws(AnalysisError) -> ProductRecord
}

/// Values read from a nutrition label photo.
public struct LabelReading: Hashable, Sendable {
    /// The values found. Fields that could not be read are in ``NutritionFacts/missingFields``.
    public var facts: NutritionFacts

    /// Creates a label reading.
    public init(facts: NutritionFacts) {
        self.facts = facts
    }
}

/// Reads nutrition labels on-device, offline (PRD CAP-6).
public protocol NutritionLabelReading: Sendable {
    /// Reads the label in `imageData`.
    ///
    /// Throws ``AnalysisError/imageUnreadable`` when the image can't be decoded and
    /// ``AnalysisError/labelUnreadable`` when no values could be read.
    func readLabel(_ imageData: Data) async throws(AnalysisError) -> LabelReading
}
