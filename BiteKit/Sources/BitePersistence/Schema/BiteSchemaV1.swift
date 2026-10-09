import Foundation
import SwiftData

/// Version 1 of Bite's on-disk schema.
///
/// CloudKit-ready rules (ARCHITECTURE §7): every attribute has a default, enums are raw
/// strings, relationships are optional, no `#Unique`. Never edit a shipped version;
/// add `BiteSchemaV2` and a migration stage instead.
enum BiteSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(1, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            MealEntity.self, MealItemEntity.self, MealPhotoEntity.self, HealthSyncEntity.self,
            LearnedPreferenceEntity.self,
        ]
    }

    @Model
    final class MealEntity {
        #Index<MealEntity>([\.loggedAt])

        @Attribute(.preserveValueOnDeletion) var id: UUID = UUID()
        var loggedAt: Date = Date.distantPast
        var name: String?
        var categoryRaw: String = "food"
        var tags: [String] = []
        var notes: String = ""
        var sourceRaw: String = "text"
        var overallConfidence: Double?
        var healthSyncEnabled: Bool = true
        var revision: Int = 0
        var createdAt: Date = Date.distantPast
        var updatedAt: Date = Date.distantPast

        @Relationship(deleteRule: .cascade, inverse: \MealItemEntity.meal)
        var items: [MealItemEntity]? = []

        @Relationship(deleteRule: .cascade, inverse: \MealPhotoEntity.meal)
        var photos: [MealPhotoEntity]? = []

        @Relationship(deleteRule: .cascade, inverse: \HealthSyncEntity.meal)
        var healthSync: HealthSyncEntity?

        init(id: UUID) {
            self.id = id
        }
    }

    @Model
    final class MealItemEntity {
        @Attribute(.preserveValueOnDeletion) var id: UUID = UUID()
        var position: Int = 0
        var name: String = ""
        var portionAmount: Double?
        var portionUnitRaw: String = "serving"
        var portionLabel: String = ""
        var calories: Double = 0
        var protein: Double = 0
        var carbohydrates: Double = 0
        var fat: Double = 0
        var estimatedCalories: Double?
        var estimatedProtein: Double?
        var estimatedCarbohydrates: Double?
        var estimatedFat: Double?
        var identityConfidence: Double?
        var portionConfidence: Double?
        var provenanceRaw: String = "user"
        var meal: MealEntity?

        init(id: UUID) {
            self.id = id
        }
    }

    @Model
    final class MealPhotoEntity {
        @Attribute(.preserveValueOnDeletion) var id: UUID = UUID()
        var fileName: String = ""
        var roleRaw: String = "primary"
        var createdAt: Date = Date.distantPast
        var meal: MealEntity?

        init(id: UUID) {
            self.id = id
        }
    }

    @Model
    final class HealthSyncEntity {
        var sampleUUIDs: [UUID] = []
        var syncVersion: Int = 0
        var syncedAt: Date = Date.distantPast
        var meal: MealEntity?

        init() {}
    }

    @Model
    final class LearnedPreferenceEntity {
        @Attribute(.preserveValueOnDeletion) var id: UUID = UUID()
        var kindRaw: String = "portion"
        var key: String = ""
        var value: String = ""
        var useCount: Int = 0
        var updatedAt: Date = Date.distantPast

        init(id: UUID) {
            self.id = id
        }
    }
}

typealias MealEntity = BiteSchemaV1.MealEntity
typealias MealItemEntity = BiteSchemaV1.MealItemEntity
typealias MealPhotoEntity = BiteSchemaV1.MealPhotoEntity
typealias HealthSyncEntity = BiteSchemaV1.HealthSyncEntity
typealias LearnedPreferenceEntity = BiteSchemaV1.LearnedPreferenceEntity
