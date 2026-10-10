# Architecture

| | |
|---|---|
| Status | v2. Phase 0 built modules, domain, persistence, design system and the app shell; Phase 1 adds services, capture, confirmation and schema V2 |
| Last updated | 2026-10-09 |
| Related | [Engineering Standards](ENGINEERING_STANDARDS.md), [MVP PRD](../product/MVP_PRD.md), [ADRs](../decisions/) |

## 1. Current state

The original onboarding prototype (`AuthEntryView`, `MeetBiteView`, callback-only view models) was retired in Phase 0. Its mascot images carry forward; its code remains in Git history.

## 2. Modules

Shared layers live in the local package `BiteKit` ([ADR-005](../decisions/ADR-005-modularization.md)). The compiler enforces boundaries through `public` APIs.

```mermaid
flowchart TD
    AppTarget["Bite app target: App, Features, Shared, Mascot"] --> DesignSystem[BiteDesignSystem]
    AppTarget --> Domain[BiteDomain]
    CompositionRoot["App/AppDependencies only"] --> Persistence[BitePersistence]
    CompositionRoot --> Services[BiteServices]
    Persistence --> Domain
    Services --> Domain
    Services --> OFF["Open Food Facts API v3"]
```

| Module | Default isolation | May import | Contains |
|---|---|---|---|
| `Bite` (app) | `MainActor` | everything below except `BiteTestSupport` | composition root, router, features, shared views, mascot views, camera |
| `BiteDesignSystem` | `MainActor` | SwiftUI | color, type, spacing, radius tokens, components |
| `BiteDomain` | `nonisolated` | Foundation | value types, rules, service and storage protocols |
| `BitePersistence` | `nonisolated` | `BiteDomain`, SwiftData, ImageIO | schema, meal store actor, photo store actor, draft store |
| `BiteServices` | `nonisolated` | `BiteDomain`, Vision, Speech, AVFoundation, ImageIO, FoundationModels, CoreAI (device only) | Open Food Facts client, label reader and parser, description parsers, food catalog, recognizers, analyzers, benchmark scoring, speech, downsampler |
| `BiteTestSupport` | `nonisolated` | `BiteDomain` | builders and in-memory fakes for tests |

Only `Bite/App/` imports `BitePersistence` or `BiteServices`; features depend on `BiteDomain` protocols. `scripts/lint.sh` enforces this.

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
        Recognition[FoodRecognition_FoundationModels_CoreAI_Vision]
        Scanner[Barcode_AVFoundation_and_Label_Vision]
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
        nutrition optional
        estimatedNutrition optional
        identityConfidence
        portionConfidence
        provenance
        barcode optional
    }
    class SavedMeal {
        id
        name
        category
        items
        tags
        createdAt
    }
    class MealDraft {
        meal
        photos
        timeFromPhoto
        nutritionWarning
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
- **Phase 1:**
  - `MealItem.nutrition == nil` means "no values yet". Totals sum only items with values, and `Meal.nutritionCompleteness` reports complete, partial or none, so an Unknown meal never shows "0 kcal".
  - Provenance is derived per value (CON-7): `MealItem.provenance(of:)` returns the item's source while a value equals its original (`estimatedNutrition`), and `.user` once it differs.
  - `Barcode` normalises UPC-E, UPC-A and EAN-8 to GTIN-13 and validates the check digit.
  - `NutritionFacts` holds per-100 g/ml and per-serving values; `NutritionCheck` is the Atwater plausibility test.
  - `MealDraft` is a meal being confirmed: the meal value, photo data not yet written, and flags such as "time from photo".
  - `SavedMeal` is a favourite: a named template of items, independent of the meal it came from.
  - `MealValidation` decides whether a draft can be saved; `RecentMeals` builds the deduplicated Recent list.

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

### Phase 1: manual first

Phase 1 ships the real interface with honest, non-AI stages. `LiveMealAnalyzer` (in `BiteServices`) routes each input:

| Input | Phase 1 stage | Result |
|---|---|---|
| Photo (camera or library) | `StubPhotoAnalyzer` | the photo with no items and no numbers; Bite says it's still learning |
| Text or voice | `MealDescriptionParser` | items with quantities, no values |
| Barcode | local history, then `OpenFoodFactsClient` | one item with database values and its barcode |
| Label | `VisionNutritionLabelReader` and `NutritionLabelParser` | one item with label values; missing fields reported |
| Recent or saved meal | handled in the feature, no analyzer | a copy with a new ID, the current time and a portion multiplier |

```mermaid
sequenceDiagram
    participant Capture as CaptureViewModel
    participant Analyzer as LiveMealAnalyzer
    participant Store as MealStoring
    participant OFF as OpenFoodFactsClient
    Capture->>Analyzer: analyze(.barcode(code))
    Analyzer->>Store: latestItem(withBarcode:)
    alt logged before
        Store-->>Analyzer: MealItem
    else new product
        Analyzer->>OFF: product(for: code)
        OFF-->>Analyzer: NutritionFacts or AnalysisError
    end
    Analyzer-->>Capture: MealDraft
    Capture->>Capture: state = confirming(draft)
```

### Phase 2: recognition

[ADR-009](../decisions/ADR-009-recognition-stack.md) replaces the photo and text stubs; barcode, label and recent-meal routes are unchanged.

| Input | Phase 2 stage | Result |
|---|---|---|
| Photo, Apple Intelligence on | `RecognitionPhotoAnalyzer` with `FoundationModelsPlateReader`, fused with `CLIPFoodClassifier` regions when the CLIP model is installed | catalog items with natural portions, catalog values and calibrated confidence |
| Photo, Apple Intelligence off | `RecognitionPhotoAnalyzer` with `ClassifierPhotoRecognizer` (CLIP), or the Phase 1 stub without the model | the same, typical servings only |
| Photo, low confidence, Private Cloud Compute opted in and online | `PrivateCloudSecondLook`: `FoundationModelsPlateReader` on `PrivateCloudComputeLanguageModel`, asking for names and counts only | merged in: the more confident identity, a count where the device only guessed; values still from the catalog; items marked |
| Text or voice | Foundation Models parser, else `MealDescriptionParser` | items with quantities, resolved against the catalog |

```mermaid
flowchart LR
    Photo[Photo_plus_LiDAR_depth] --> Reader[FoundationModelsPlateReader_names_counts_containers]
    Photo --> Regions[RegionFinder_Vision_foreground_masks]
    Regions --> Clip[CLIPFoodClassifier_on_CoreAI]
    Reader --> Fuse[FusedPhotoRecognizer]
    Clip --> Fuse
    Fuse --> Portion[PortionEstimator_depth_count_container_typical]
    Portion --> Catalog[FoodCatalog_values]
    Catalog --> Calibrate[ConfidenceCalibrator_Platt]
    Calibrate --> Draft[MealDraft]
```

`OnDevicePhotoRecognizer` picks the stage per photo, because Apple Intelligence can change while the app runs; when nothing can run, `LiveMealAnalyzer` falls back to the stub. Opening the capture sheet prewarms the Foundation Models session. The CLIP model is specialized for the device in the background at launch, so a photo taken before it is ready skips CLIP instead of waiting. A recognised draft carries `DraftRecognition`: a box per item in the photo and whether another angle could help. With several foods, the capture sheet goes through a `selecting` state first (REC-4), then `confirming`. The editor tints the boxes by confidence and names what Bite is least sure about (REC-2), shows identity and portion badges (REC-3), shows grams only for high-confidence portions (REC-6), asks before saving a low-confidence meal (CON-2), and offers another angle that replaces or merges with the estimate (REC-5). UI tests drive this through `-fake-recognition`. When overall confidence is low and the user has turned on Private Cloud Compute in Settings, `RecognitionPhotoAnalyzer` asks a `SecondLooking` service and records the result in `DraftRecognition.cloudCheck`, which shows a "Checked with Private Cloud Compute" badge or, when today's limit is reached, a note that the estimate is the device's alone. Settings offers the toggle only when `AppDependencies.hasPrivateCloudCompute` is true (the entitlement is in place) or a UI test passes `-fake-private-cloud-compute`. In Photo mode the camera switches to the LiDAR camera on Pro iPhones; Barcode and Label switch back for the macro lens. Depth sets the portion only when the photo holds one uncounted food: `DepthMap` fits the table plane and measures the volume above it, and a fill factor the benchmark refits turns that into grams.

- Recognizers return `RecognizedFood`: a catalog `Food`, servings, where the portion came from, and an uncalibrated identity score. `ConfidenceCalibrator` maps scores to `Confidence` per recognizer; overall confidence is the calorie-weighted item confidence.
- `FoodCatalog` ([ADR-010](../decisions/ADR-010-nutrition-source.md)) is the only source of values. Models choose from its dish names through a guided-generation schema, so they can't invent foods or numbers.
- Core AI exists only in the device SDK, so `CLIPFoodClassifier` is compiled under `#if canImport(CoreAI)`. The other types build everywhere.
- The benchmark (`RecognitionVariant`, `BenchmarkRow.measure`, `BenchmarkReport`) runs the same recognizers in the `BiteEvaluations` test target on a simulator, and from the Debug benchmark screen on a device.

## 6. Key service protocols

All live in `BiteDomain`. Storage (Phase 0, extended in Phase 1):

```swift
public protocol MealStoring: Sendable {
    @discardableResult
    func save(_ meal: Meal) async throws -> Meal  // upsert by id, bumps revision, returns saved value
    func delete(mealID: Meal.ID) async throws      // removes entity, then photo files
    func meals(in interval: DateInterval) async throws -> [Meal]
    func mealUpdates(in interval: DateInterval) -> AsyncStream<[Meal]>
    func meal(id: Meal.ID) async throws -> Meal?                       // Phase 1
    func mealUpdates(id: Meal.ID) -> AsyncStream<Meal?>                // Phase 1; nil after delete
    func latestItem(withBarcode barcode: Barcode) async throws -> MealItem?  // Phase 1
    func earliestLoggedAt() async throws -> Date?                      // Phase 1; Diary paging
}

public protocol PhotoStoring: Sendable {
    func save(_ imageData: Data, mealID: Meal.ID, role: PhotoRole) async throws -> MealPhoto
    func thumbnailURL(for photo: MealPhoto) async throws -> URL
    func imageURL(for photo: MealPhoto) async throws -> URL           // Phase 1; full-size original
    func deletePhoto(_ photo: MealPhoto) async throws                 // Phase 1
    func deletePhotos(for mealID: Meal.ID) async throws
    func removeOrphans(keeping mealIDs: Set<Meal.ID>) async throws
}

public protocol SavedMealStoring: Sendable { /* save, delete, savedMeals(), savedMealUpdates() */ }
public protocol DraftStoring: Sendable { /* saveDraft, loadDraft, clearDraft: one recovery draft */ }
```

Analysis (Phase 1). Typed throws are kept only where the UI switches over a closed error set:

```swift
public protocol MealAnalyzing: Sendable {
    func analyze(_ input: MealInput) async throws(AnalysisError) -> MealDraft
}

public protocol ProductLookup: Sendable {
    func product(for barcode: Barcode) async throws(AnalysisError) -> ProductRecord
}

public protocol NutritionLabelReading: Sendable {
    func readLabel(_ imageData: Data) async throws(AnalysisError) -> LabelReading
}

public protocol SpeechTranscribing: Sendable {
    func transcribe(locale: Locale) -> AsyncThrowingStream<TranscriptionEvent, any Error>
}

public enum AnalysisError: Error {
    case noFoodDetected, imageUnreadable, labelUnreadable, productNotFound, productHasNoValues
    case offline, serviceUnavailable, cancelled
}
```

Recognition (Phase 2). These live in `BiteServices`, behind `MealAnalyzing`, because only the composition root uses them:

```swift
public protocol PhotoRecognizing: Sendable {
    func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood]
}

public protocol FoodImageClassifying: Sendable {
    func probabilities(for image: CGImage) async throws -> [(food: Food, probability: Double)]
}

public protocol SecondLooking: Sendable {
    func secondLook(at image: CGImage) async -> SecondLookResult  // foods, limitReached or unavailable
}
```

The Debug benchmark screen uses `BenchmarkStoring` and `BenchmarkRunning` from `BiteDomain`, so it stays out of `BiteServices` like every other feature.

Drafts for later phases:

```swift
protocol HealthSyncing: Sendable {
    func sync(_ meal: Meal) async throws(HealthSyncError) -> HealthSyncRecord
    func remove(_ record: HealthSyncRecord) async throws(HealthSyncError)
}
```

## 7. Persistence

SwiftData, local only ([ADR-003](../decisions/ADR-003-persistence.md)).

- **Schema:** `BiteSchemaV1: VersionedSchema` with nested entities `MealEntity`, `MealItemEntity`, `MealPhotoEntity`, `HealthSyncEntity`, `LearnedPreferenceEntity`. `BiteMigrationPlan` lists every schema version.
- **Schema V2 (Phase 1)** is the first migration, a lightweight stage. V1 stays frozen in its own file.
  - `MealItemEntity.hasNutrition` (default `true`, so existing rows keep their values) and `MealItemEntity.barcode`;
  - new `SavedMealEntity` and `SavedMealItemEntity` for favourites.
  - A test writes an on-disk V1 store, reopens it as V2 and checks every field.
- **Recovery draft (Phase 1):** `FileDraftStore` keeps one unsaved meal as JSON plus photo data under `Application Support/Drafts/`, a folder the photo orphan sweep never touches, with complete file protection. The save time is stored inside the JSON.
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

**Saving a draft (Phase 1).** Photos are written first so a saved meal never points at a missing file. If the meal save fails, the photos just written are deleted and the user's entries stay on screen. A crash between the two steps leaves orphaned files, which the launch sweep removes. Editing a meal and removing its photo deletes that file after the context saves.

```mermaid
sequenceDiagram
    participant Editor as MealEditorModel
    participant Photos as PhotoStoring
    participant Store as MealStoring
    participant Drafts as DraftStoring
    Editor->>Photos: save(imageData, mealID, role)
    Photos-->>Editor: MealPhoto
    Editor->>Store: save(meal with photos)
    alt save fails
        Store-->>Editor: error
        Editor->>Photos: deletePhoto(each new photo)
        Editor->>Editor: alert with Try again or Save without photo
    else saved
        Store-->>Editor: saved Meal
        Editor->>Drafts: clearDraft()
        Editor->>Editor: success haptic, dismiss
    end
```

**Failures (REC-8).** Every `AnalysisError` maps once to a `FailureContent` (message, mascot expression, actions) shown by one `CaptureFailureView`. Raw error text is never shown.

```mermaid
flowchart LR
    Error[AnalysisError] --> Map["FailureContent mapping"]
    Map --> View[CaptureFailureView]
    View --> Retake
    View --> ChooseAnother["Choose another photo"]
    View --> Describe["Describe meal"]
    View --> Unknown["Save as unknown"]
    View --> EnterValues["Enter values"]
    View --> ScanLabel["Scan the label"]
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
