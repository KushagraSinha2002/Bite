import Foundation

/// Stores meal photos as files.
///
/// The live implementation is `FilePhotoStore` in `BitePersistence`.
public protocol PhotoStoring: Sendable {
    /// Saves a photo for a meal, downscaling it and stripping metadata such as GPS.
    func save(_ imageData: Data, mealID: Meal.ID, role: PhotoRole) async throws -> MealPhoto

    /// A small JPEG for lists, regenerated if the system purged it.
    func thumbnailURL(for photo: MealPhoto) async throws -> URL

    /// The full-size original, for the meal detail screen.
    func imageURL(for photo: MealPhoto) async throws -> URL

    /// Deletes one photo's original and thumbnail. Deleting missing files is not an error.
    func deletePhoto(_ photo: MealPhoto) async throws

    /// Deletes every photo file of a meal. Deleting missing files is not an error.
    func deletePhotos(for mealID: Meal.ID) async throws

    /// Deletes photo files whose meal is not in `mealIDs`.
    func removeOrphans(keeping mealIDs: Set<Meal.ID>) async throws
}
