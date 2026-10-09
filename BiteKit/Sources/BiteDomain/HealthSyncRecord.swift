import Foundation

/// What Bite last wrote to Apple Health for a meal (ADR-004).
public struct HealthSyncRecord: Hashable, Sendable {
    /// The meal the samples belong to.
    public let mealID: Meal.ID
    /// UUIDs of the HealthKit samples written for the meal.
    public var sampleUUIDs: [UUID]
    /// The ``Meal/revision`` that was written.
    public var syncVersion: Int
    /// When the samples were written.
    public var syncedAt: Date

    /// Creates a sync record.
    public init(mealID: Meal.ID, sampleUUIDs: [UUID], syncVersion: Int, syncedAt: Date = .now) {
        self.mealID = mealID
        self.sampleUUIDs = sampleUUIDs
        self.syncVersion = syncVersion
        self.syncedAt = syncedAt
    }
}
