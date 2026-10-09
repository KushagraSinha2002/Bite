# Architecture

| | |
|---|---|
| Status | v1. Phase 0 implements modules, domain, persistence, design system, and the app shell |
| Last updated | 2026-10-09 |
| Related | [Engineering Standards](ENGINEERING_STANDARDS.md), [MVP PRD](../product/MVP_PRD.md), [ADRs](../decisions/) |

## 1. Current state

The original onboarding prototype (`AuthEntryView`, `MeetBiteView`, callback-only view models) was retired in Phase 0. Its mascot images carry forward; its code remains in Git history.

## 2. Modules

Shared layers live in the local package `BiteKit` ([ADR-005](../decisions/ADR-005-modularization.md)). The compiler enforces boundaries through `public` APIs.

```mermaid
flowchart TD
    AppTarget["Bite app target: App, Features, Mascot"] --> DesignSystem[BiteDesignSystem]
    AppTarget --> Domain[BiteDomain]
    CompositionRoot["App/AppDependencies only"] --> Persistence[BitePersistence]
    Persistence --> Domain
```

| Module | Default isolation | May import | Contains |
|---|---|---|---|
| `Bite` (app) | `MainActor` | everything below | composition root, router, features, mascot views |
| `BiteDesignSystem` | `MainActor` | SwiftUI | color, type, spacing, radius tokens, components |
| `BiteDomain` | `nonisolated` | Foundation | value types, rules, storage protocols |
| `BitePersistence` | `nonisolated` | `BiteDomain`, SwiftData, ImageIO | schema, meal store actor, photo store actor |

Only `Bite/App/` imports `BitePersistence`; features depend on `BiteDomain` protocols. `scripts/lint.sh` enforces this.

### Concurrency model

- UI code (views, view models, router, preferences) runs on the main actor by default.
- Storage runs in two actors: `SwiftDataMealStore` and `FilePhotoStore`. Their work never runs on the main thread.
- Only `Sendable` value types cross between them. SwiftData `@Model` objects never leave `BitePersistence`, because `PersistentModel` is not `Sendable`.

```mermaid
sequenceDiagram
    participant View as DiaryView (MainActor)
    participant VM as DiaryViewModel (MainActor)
    participant Store as SwiftDataMealStore (actor)
    participant DB as SwiftData ModelContext
    View->>VM: task started
    VM->>Store: mealUpdates(in: interval)
    Store->>DB: fetch MealEntity
    DB-->>Store: entities
    Store-->>VM: [Meal] value types
    VM-->>View: observable state change
```

## 3. Layers (target, all phases)

```mermaid
flowchart TD
    AppShell[App_shell_and_composition_root] --> Features
    subgraph Features [Features]
        Onboarding
        Home
        Capture
        Confirm
        Diary
        Share
        Settings
    end
    Features --> Domain[Domain_models_and_use_cases]
    Features --> DesignSystem[DesignSystem]
    Features --> Mascot[Mascot]
    Domain --> ServiceProtocols[Service_protocols]
    ServiceProtocols --> Implementations
    subgraph Implementations [Service implementations]
        Recognition[FoodRecognition_CoreML_Vision]
        Scanner[Barcode_and_Label_VisionKit]
        Speech[Speech_on_device]
        Nutrition[NutritionLookup]
        Health[HealthKitSync]
        Store[SwiftData_store]
        Photos[PhotoStore]
    end
```

**Dependency rule:** arrows point inward. `Domain` imports only Foundation. Features depend on service **protocols**, never implementations. The composition root wires implementations.

## 4. Domain model

Implemented in `BiteKit/Sources/BiteDomain` as `Sendable`, `Hashable` value types.

```mermaid
classDiagram
    class Meal {
        id
        loggedAt
        name optional
        category
        tags
        notes
        source
        overallConfidence
        healthSyncEnabled
        revision
        createdAt
        updatedAt
    }
    class MealItem {
        id
        position
        name
        portion
        nutrition
        estimatedNutrition optional
        identityConfidence
        portionConfidence
        provenance
    }
    class Nutrition {
        calories
        protein
        carbohydrates
        fat
    }
    class MealPhoto {
        id
        mealID
        fileName
        role
        createdAt
    }
    class HealthSyncRecord {
        mealID
        sampleUUIDs
        syncVersion
        syncedAt
    }
    class LearnedPreference {
        id
        kind
        key
        value
        useCount
        updatedAt
    }
    Meal "1" --> "many" MealItem
    Meal "1" --> "many" MealPhoto
    MealItem --> Nutrition
    Meal "1" --> "0..1" HealthSyncRecord
```

- `category`: food or a beverage type (water, tea, coffee, alcohol, other).
- `source`: camera, library, text, voice, barcode, label, repeat.
- `provenance` per value: label, database, estimate, user.
- `MealPhoto.role`: primary or additional angle.
- `LearnedPreference` outlives meals (usual portions, plates, cups, coffee orders) and has no photo or meal reference.
- `Meal.name == nil` is an Unknown meal (CON-4).
- `Meal.revision` increments on every saved edit and becomes `HKMetadataKeySyncVersion` ([ADR-004](../decisions/ADR-004-healthkit-sync.md)).
- `MealItem.estimatedNutrition` keeps the original estimate next to user edits (correction history, CON-3).
- `MealDay` groups meals by calendar day with a midnight reset (HOM-3).

## 5. Analysis pipeline

```mermaid
flowchart LR
    Input[Photo_or_text_or_voice] --> Route{Input_type}
    Route -->|barcode| Barcode[Barcode_lookup]
    Route -->|label| Label[Label_OCR]
    Route -->|photo| Segment[Segment_regions]
    Route -->|text_or_voice| Parse[Parse_description]
    Segment --> Classify[Classify_items]
    Classify --> Portion[Estimate_portion]
    Portion --> Resolve[Resolve_nutrition]
    Parse --> Resolve
    Barcode --> Draft[Draft_meal]
    Label --> Draft
    Resolve --> Personalize[Apply_learned_preferences]
    Personalize --> Draft
    Draft --> Confirm[Confirmation_sheet]
```

- Models identify and segment. **Nutrition values come from deterministic lookup** (label, database), never from a language model inventing numbers.
- Every stage returns confidence; the draft meal carries per-item and overall confidence.
- The pipeline sits behind a `MealAnalyzing` protocol so a cloud implementation can be added post-MVP without changing features.

## 6. Key service protocols

Implemented in Phase 0 (`BiteDomain`):

```swift
public protocol MealStoring: Sendable {
    @discardableResult
    func save(_ meal: Meal) async throws -> Meal  // upsert by id, bumps revision, returns saved value
    func delete(mealID: Meal.ID) async throws      // removes entity, then photo files
    func meals(in interval: DateInterval) async throws -> [Meal]
    func mealUpdates(in interval: DateInterval) -> AsyncStream<[Meal]>
}

public protocol PhotoStoring: Sendable {
    func save(_ imageData: Data, mealID: Meal.ID, role: PhotoRole) async throws -> MealPhoto
    func thumbnailURL(for photo: MealPhoto) async throws -> URL
    func deletePhotos(for mealID: Meal.ID) async throws
    func removeOrphans(keeping mealIDs: Set<Meal.ID>) async throws
}
```

Drafts for later phases. Typed throws are kept only where the UI switches over a closed error set:

```swift
protocol MealAnalyzing: Sendable {
    func analyze(_ input: MealInput) async throws(AnalysisError) -> MealDraft
}

protocol HealthSyncing: Sendable {
    func sync(_ meal: Meal) async throws(HealthSyncError) -> HealthSyncRecord
    func remove(_ record: HealthSyncRecord) async throws(HealthSyncError)
}
```

## 7. Persistence

SwiftData, local only ([ADR-003](../decisions/ADR-003-persistence.md)).

- **Schema:** `BiteSchemaV1: VersionedSchema` with nested entities `MealEntity`, `MealItemEntity`, `MealPhotoEntity`, `HealthSyncEntity`, `LearnedPreferenceEntity`. `BiteMigrationPlan` lists every schema version; V1 has no stages.
- **CloudKit-ready rules** (so sync can be added by migration later):
  - every attribute has a default; enums are stored as raw strings;
  - relationships are optional, delete rules are `.cascade` or `.nullify`;
  - no `#Unique`; identity is a UUID `id` with `.preserveValueOnDeletion`;
  - `#Index` on `loggedAt`.
- **Store:** `Application Support/Bite/Bite.store`, CloudKit off. Previews, tests, and UI tests use an in-memory container.
- **Photos** (`FilePhotoStore`):
  - originals: `Application Support/Photos/<mealID>/<photoID>.heic`, longest edge at most 2048 px, metadata (including GPS) stripped; JPEG is the fallback where the HEIC encoder is unavailable;
  - thumbnails: `Caches/Thumbnails/<photoID>.jpg`, regenerated if the system purges them;
  - written atomically with `completeFileProtectionUntilFirstUserAuthentication`;
  - the database stores only file names, never absolute paths (container paths change on reinstall and restore).
- **Deletion order:** delete the entity and save, then delete the photo files. An orphan sweep at launch (`SwiftDataMealStore.removeOrphanedPhotos()`) removes files whose meal no longer exists, covering a crash between the two steps.

```mermaid
sequenceDiagram
    participant VM as ViewModel
    participant Store as SwiftDataMealStore
    participant Photos as FilePhotoStore
    VM->>Store: delete(mealID)
    Store->>Store: delete MealEntity (cascade items, photos rows)
    Store->>Store: save context
    Store->>Photos: deletePhotos(for: mealID)
    Photos-->>Store: files removed
    Store-->>VM: listeners receive fresh [Meal]
```

## 8. HealthKit

See [ADR-004](../decisions/ADR-004-healthkit-sync.md). Bite tags every sample with its meal ID in metadata, stores sample UUIDs in `HealthSyncRecord`, and replaces samples on edit.

## 9. Mascot

Until Phase 4, `Bite/Mascot/` shows the 2D PNG expressions with a gentle float that respects Reduce Motion. In Phase 4 the mascot code owns:

- RealityKit view wrapper for SwiftUI.
- State machine (`idle`, `thinking`, `joy`, ...).
- Touch-to-spring deformation driver.
- Static fallback for Reduce Motion and Reduce Bite animations.
- Speech bubble component.

Features request states (`mascot.show(.thinking)`); they never touch RealityKit directly.

## 10. Navigation and dependencies

Inspired by Apple's Wishlist sample:

- `TabView` app shell with `Tab("Home")` and `Tab("Diary")`, each holding a `NavigationStack(path:)`.
- `AppRouter` (`@MainActor @Observable`) owns the selected tab, a typed `[Route]` path per tab, and the presented sheet. Routes carry IDs, not models.
- Capture is a prominent glass toolbar button (`.buttonStyle(.glassProminent)`) that opens a sheet with a zoom transition (`matchedTransitionSource` + `.navigationTransition(.zoom)`). It is not a search-role tab.
- Liquid Glass is used only for floating controls; content (cards, lists, sheets' content) uses solid design-system colors.
- `AppDependencies` is the single composition root with `live`, `preview`, and `uiTesting` variants. Services reach views through `@Entry` environment values typed as protocols; views pass them into view model initializers.

```mermaid
flowchart TD
    BiteApp --> RootView
    RootView --> TabView
    TabView --> HomeTab["Tab Home: NavigationStack"]
    TabView --> DiaryTab["Tab Diary: NavigationStack"]
    HomeTab --> HomeView
    DiaryTab --> DiaryView
    HomeView -->|"capture button, zoom"| CaptureSheet["Capture sheet"]
```

## 11. Post-MVP extension points

| Future feature | Extension point |
|---|---|
| Cloud AI | New `MealAnalyzing` implementation behind a router |
| Accounts and sync | Auth service + sync layer over the versioned SwiftData schema |
| iPad and Mac | Adaptive layouts already in place; add size-class-specific navigation |
| Apple Watch, Siri | Domain and services are UI-independent and reusable |
