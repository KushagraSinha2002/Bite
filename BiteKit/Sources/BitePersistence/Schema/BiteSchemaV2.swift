import Foundation
import SwiftData

/// Version 2 of Bite's on-disk schema (Phase 1), reached from V1 by a lightweight stage.
///
/// Changes from V1:
/// - `MealItemEntity.hasNutrition` (default `true`, so V1 rows keep their values) and
///   `MealItemEntity.barcode`.
/// - New `SavedMealEntity` and `SavedMealItemEntity` for favourites.
///
/// CloudKit-ready rules (ARCHITECTURE §7): every attribute has a default, enums are raw
/// strings, relationships are optional, no `#Unique`. Never edit a shipped version;
/// add a new version and a migration stage instead.
enum BiteSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(2, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            MealEntity.self, MealItemEntity.self, MealPhotoEntity.self, HealthSyncEntity.self,
            LearnedPreferenceEntity.self, SavedMealEntity.self, SavedMealItemEntity.self,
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
        var hasNutrition: Bool = true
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
        var barcode: String?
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

    @Model
    final class SavedMealEntity {
        @Attribute(.preserveValueOnDeletion) var id: UUID = UUID()
        var name: String = ""
        var categoryRaw: String = "food"
        var tags: [String] = []
        var sourceMealID: UUID?
        var createdAt: Date = Date.distantPast
        var updatedAt: Date = Date.distantPast

        @Relationship(deleteRule: .cascade, inverse: \SavedMealItemEntity.savedMeal)
        var items: [SavedMealItemEntity]? = []

        init(id: UUID) {
            self.id = id
        }
    }

    @Model
    final class SavedMealItemEntity {
        @Attribute(.preserveValueOnDeletion) var id: UUID = UUID()
        var position: Int = 0
        var name: String = ""
        var portionAmount: Double?
        var portionUnitRaw: String = "serving"
        var portionLabel: String = ""
        var hasNutrition: Bool = true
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
        var barcode: String?
        var savedMeal: SavedMealEntity?

        init(id: UUID) {
            self.id = id
        }
    }
}

typealias MealEntity = BiteSchemaV2.MealEntity
typealias MealItemEntity = BiteSchemaV2.MealItemEntity
typealias MealPhotoEntity = BiteSchemaV2.MealPhotoEntity
typealias HealthSyncEntity = BiteSchemaV2.HealthSyncEntity
typealias LearnedPreferenceEntity = BiteSchemaV2.LearnedPreferenceEntity
typealias SavedMealEntity = BiteSchemaV2.SavedMealEntity
typealias SavedMealItemEntity = BiteSchemaV2.SavedMealItemEntity
