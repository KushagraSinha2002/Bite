# ADR-003: Local persistence with SwiftData

- Status: Accepted
- Date: 2026-10-09

## Context

The MVP stores meals, items, photos, tags, sync records, and learned preferences locally. Post-MVP, account-based multi-device sync is planned, through CloudKit or a Bite backend (undecided).

## Options considered

1. **SwiftData.** Native, integrates with SwiftUI, schema versioning and migrations, optional CloudKit later.
2. **Core Data.** Mature, more verbose; SwiftData builds on it.
3. **SQLite via a package (GRDB).** Full control, third-party dependency, more code.

## Decision

SwiftData, local store only, CloudKit disabled.

- `@Model` types stay in the storage layer and map to domain value types.
- Versioned schema from day one (`VersionedSchema` + `SchemaMigrationPlan`).
- Photos stored as files in the app container; the database holds relative paths.
- Deleting a meal deletes its photo files in the same operation.

## Consequences

- Fast to build; previews and tests use in-memory containers.
- Sync can be added later via migration without rewriting features.
- SwiftData's maturity must be watched; the storage protocol keeps a swap possible.

## Amendment 1 (2026-10-09, Phase 0)

Implementation details decided while building Phase 0:

- **Value types at the boundary (reaffirmed).** `@Model` entities are `internal` to `BitePersistence`. Features never use `@Query`. Reads come from `MealStoring.meals(in:)` and `mealUpdates(in:)`, which returns an `AsyncStream<[Meal]>` that yields again after every write. Reasons: `PersistentModel` is not `Sendable` under Swift 6, and one value-type model serves storage, analysis, HealthKit, and sharing. Cost: mapping code, covered by round-trip tests.
- **Schema rules that keep CloudKit possible.** Every attribute has a default, relationships are optional, delete rules are `.cascade` or `.nullify`, there is no `#Unique`, and enums are stored as raw strings. Identity is a UUID `id` with `.preserveValueOnDeletion` so persistent history keeps it for a future sync layer.
- **Photos as files, not `@Attribute(.externalStorage)`.** External storage is only a hint (small blobs stay inline), gives no file URL, and isn't carried by CloudKit sync. Originals go to Application Support, thumbnails to Caches (regenerated when purged). The database stores file names relative to those roots, never absolute paths.
- **Store actor.** `SwiftDataMealStore` is a plain `actor` that creates its `ModelContext` lazily inside the actor. A `@ModelActor` created on the main actor would run its work on the main thread.

## Revisit when

- Post-MVP sync design chooses a Bite backend whose model conflicts with SwiftData.
- Performance problems appear with large histories.
