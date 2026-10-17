import Foundation

/// A photo captured or picked for a draft, not yet written to the photo store.
public struct DraftPhoto: Identifiable, Hashable, Sendable {
    /// Identity within the draft.
    public let id: UUID
    /// Downsampled image data (JPEG or HEIC).
    public var data: Data
    /// When the photo was taken, read from its metadata, if known.
    public var capturedAt: Date?
    /// Why the photo was taken.
    public var role: PhotoRole

    /// Creates a draft photo.
    public init(id: UUID = UUID(), data: Data, capturedAt: Date? = nil, role: PhotoRole = .primary) {
        self.id = id
        self.data = data
        self.capturedAt = capturedAt
        self.role = role
    }
}

/// A meal being confirmed: the meal value plus everything not yet saved.
///
/// Drafts come from an analyzer, a recent or saved meal, or the recovery store. Nothing in
/// a draft is on disk until the user saves (PRD CON-5).
public struct MealDraft: Hashable, Sendable {
    /// The meal as it will be saved. Its ``Meal/photos`` are photos already stored, which
    /// only happens when editing a saved meal.
    public var meal: Meal
    /// Photos to write when the draft is saved.
    public var newPhotos: [DraftPhoto]
    /// Whether ``Meal/loggedAt`` was taken from a library photo's capture time.
    public var isTimeFromPhoto: Bool
    /// Pack or database facts per item, so servings can be rescaled while editing.
    public var facts: [MealItem.ID: NutritionFacts]
    /// Regions and suggestions from photo recognition; `nil` for every other draft.
    public var recognition: DraftRecognition?

    /// Creates a draft.
    public init(
        meal: Meal,
        newPhotos: [DraftPhoto] = [],
        isTimeFromPhoto: Bool = false,
        facts: [MealItem.ID: NutritionFacts] = [:],
        recognition: DraftRecognition? = nil
    ) {
        self.meal = meal
        self.newPhotos = newPhotos
        self.isTimeFromPhoto = isTimeFromPhoto
        self.facts = facts
        self.recognition = recognition
    }

    /// How far back a library photo's capture time is trusted as the meal time.
    public static let photoTimeWindow: TimeInterval = 7 * 24 * 3600

    /// The meal time to use for a photo taken at `capturedAt`: the capture time when it is
    /// within the last 7 days and not in the future, otherwise `nil`.
    public static func mealTime(forPhotoTakenAt capturedAt: Date?, now: Date) -> Date? {
        guard let capturedAt, capturedAt <= now, now.timeIntervalSince(capturedAt) <= photoTimeWindow else {
            return nil
        }
        return capturedAt
    }

    /// A fresh draft that repeats `meal` (PRD CAP-7).
    ///
    /// The copy gets a new ID, the current time and source ``MealSource/repeatMeal``.
    /// Photos are not carried over, and every item is scaled by `multiplier`.
    public static func repeating(_ meal: Meal, multiplier: Double = 1, now: Date) -> MealDraft {
        repeating(
            name: meal.name, category: meal.category, tags: meal.tags, items: meal.items,
            multiplier: multiplier, now: now
        )
    }

    /// A fresh draft from a saved meal (favourite), scaled by `multiplier`.
    public static func repeating(_ saved: SavedMeal, multiplier: Double = 1, now: Date) -> MealDraft {
        repeating(
            name: saved.name, category: saved.category, tags: saved.tags, items: saved.items,
            multiplier: multiplier, now: now
        )
    }

    private static func repeating(
        name: String?,
        category: MealCategory,
        tags: [String],
        items: [MealItem],
        multiplier: Double,
        now: Date
    ) -> MealDraft {
        let copiedItems = items.enumerated().map { index, item in
            MealItem(
                position: index,
                name: item.name,
                portion: item.portion,
                nutrition: item.nutrition,
                estimatedNutrition: item.estimatedNutrition,
                identityConfidence: item.identityConfidence,
                portionConfidence: item.portionConfidence,
                provenance: item.provenance,
                barcode: item.barcode
            )
            .scaled(by: multiplier)
        }
        let meal = Meal(
            loggedAt: now,
            name: name,
            category: category,
            tags: tags,
            source: .repeatMeal,
            items: copiedItems,
            createdAt: now,
            updatedAt: now
        )
        return MealDraft(meal: meal)
    }
}

/// What the user gave Bite to analyse.
public enum MealInput: Sendable {
    /// A photo from the camera (`source == .camera`) or the library (`.library`).
    case photo(DraftPhoto, source: MealSource)
    /// A typed description.
    case text(String)
    /// A spoken description, already transcribed.
    case voice(String)
    /// A scanned product barcode.
    case barcode(Barcode)
    /// A photo of a nutrition label, with the barcode if the label scan followed a failed lookup.
    case label(imageData: Data, barcode: Barcode?)
}

/// Why analysis failed. A closed set: the capture screen shows one friendly state per case
/// (PRD REC-8) and never raw error text.
public enum AnalysisError: Error, Hashable, Sendable, CaseIterable {
    /// The photo contains no recognisable food.
    case noFoodDetected
    /// The image could not be decoded, or is too dark or blurry to use.
    case imageUnreadable
    /// No nutrition values could be read from the label photo.
    case labelUnreadable
    /// The product database has no record for the barcode.
    case productNotFound
    /// The product database knows the barcode but has no nutrition values for it.
    case productHasNoValues
    /// There is no network connection.
    case offline
    /// The database timed out, rate-limited the request or is down.
    case serviceUnavailable
    /// Today's photo-recognition limit is reached.
    case dailyLimitReached
    /// The user cancelled.
    case cancelled
}
