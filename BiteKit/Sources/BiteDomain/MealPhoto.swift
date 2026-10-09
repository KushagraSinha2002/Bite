import Foundation

/// A photo attached to a meal.
///
/// Only the file name is stored. The full location is resolved by a ``PhotoStoring``
/// implementation, because container paths change on reinstall and restore.
public struct MealPhoto: Identifiable, Hashable, Sendable, Codable {
    /// Stable identity; also the base of the file name.
    public let id: UUID
    /// The meal this photo belongs to.
    public let mealID: Meal.ID
    /// The original's file name, for example `"6F1C….heic"`.
    public let fileName: String
    /// Why the photo was taken.
    public var role: PhotoRole
    /// When the photo was saved.
    public let createdAt: Date

    /// Creates a photo reference.
    public init(id: UUID = UUID(), mealID: Meal.ID, fileName: String, role: PhotoRole, createdAt: Date = .now) {
        self.id = id
        self.mealID = mealID
        self.fileName = fileName
        self.role = role
        self.createdAt = createdAt
    }
}
