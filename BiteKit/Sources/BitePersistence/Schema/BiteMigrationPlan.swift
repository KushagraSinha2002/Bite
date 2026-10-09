import SwiftData

/// Every schema version Bite has shipped, oldest first, and how to move between them.
enum BiteMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [BiteSchemaV1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}
