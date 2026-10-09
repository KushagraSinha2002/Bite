import SwiftData

/// Every schema version Bite has shipped, oldest first, and how to move between them.
enum BiteMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [BiteSchemaV1.self, BiteSchemaV2.self]
    }

    static var stages: [MigrationStage] {
        [v1ToV2]
    }

    /// Adds item nutrition flags, item barcodes and saved meals. Every new attribute has a
    /// default, so the migration is lightweight.
    static var v1ToV2: MigrationStage {
        .lightweight(fromVersion: BiteSchemaV1.self, toVersion: BiteSchemaV2.self)
    }
}
