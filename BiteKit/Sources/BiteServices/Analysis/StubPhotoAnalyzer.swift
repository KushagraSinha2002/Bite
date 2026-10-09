import BiteDomain
import Foundation

/// Phase 1's photo stage: keeps the photo and invents nothing.
///
/// The draft has no items and no name, so the confirmation sheet shows Bite saying it is
/// still learning and asks what's on the plate. Phase 2 replaces this with recognition.
public struct StubPhotoAnalyzer: Sendable {
    /// Creates the analyzer.
    public init() {}

    /// A draft holding `photo`, downsampled and stripped of metadata by ``ImageDownsampler``.
    ///
    /// The capture time is the photo's own `capturedAt`, or else its EXIF time. A library
    /// photo taken within the last 7 days sets the meal time to its capture time.
    /// Throws ``AnalysisError/imageUnreadable`` when the photo can't be decoded.
    public func draft(for photo: DraftPhoto, source: MealSource, now: Date) throws(AnalysisError) -> MealDraft {
        let prepared = try ImageDownsampler.draftPhoto(from: photo.data, role: photo.role)
        let ready = DraftPhoto(
            id: photo.id, data: prepared.data, capturedAt: photo.capturedAt ?? prepared.capturedAt, role: photo.role)
        let photoTime = source == .library ? MealDraft.mealTime(forPhotoTakenAt: ready.capturedAt, now: now) : nil
        let meal = Meal(loggedAt: photoTime ?? now, source: source, createdAt: now, updatedAt: now)
        return MealDraft(meal: meal, newPhotos: [ready], isTimeFromPhoto: photoTime != nil)
    }
}
