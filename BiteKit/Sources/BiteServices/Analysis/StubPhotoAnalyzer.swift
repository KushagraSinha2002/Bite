import BiteDomain
import Foundation
import ImageIO

/// Phase 1's photo stage: keeps the photo and invents nothing.
///
/// The draft has no items and no name, so the confirmation sheet shows Bite saying it is
/// still learning and asks what's on the plate. Phase 2 replaces this with recognition.
public struct StubPhotoAnalyzer: Sendable {
    /// Creates the analyzer.
    public init() {}

    /// A draft holding `photo`.
    ///
    /// A library photo taken within the last 7 days sets the meal time to its capture time.
    /// Throws ``AnalysisError/imageUnreadable`` when the photo can't be decoded.
    public func draft(for photo: DraftPhoto, source: MealSource, now: Date) throws(AnalysisError) -> MealDraft {
        guard let image = CGImageSourceCreateWithData(photo.data as CFData, nil), CGImageSourceGetCount(image) > 0
        else {
            throw .imageUnreadable
        }
        let photoTime = source == .library ? MealDraft.mealTime(forPhotoTakenAt: photo.capturedAt, now: now) : nil
        let meal = Meal(loggedAt: photoTime ?? now, source: source, createdAt: now, updatedAt: now)
        return MealDraft(meal: meal, newPhotos: [photo], isTimeFromPhoto: photoTime != nil)
    }
}
