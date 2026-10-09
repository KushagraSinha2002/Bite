# ADR-005: Modularization with a local Swift package

- Status: Accepted
- Date: 2026-10-09

## Context

Phase 0 sets the structure every later feature lands in. The MVP is built by one person, but the codebase should follow the boundaries of an established product so that features, storage, and future sync can evolve independently. Folder conventions alone don't stop a view from reaching into storage.

## Options considered

1. **Folders in the app target.** Simplest. Boundaries depend on discipline; extracting packages later is a refactor.
2. **One local package, `BiteKit`, with several targets.** The compiler enforces boundaries through `public` APIs. Previews and package tests build only the module they need. Apple's Backyard Birds sample keeps its SwiftData models in a local package.
3. **Many packages, one per module.** Strongest isolation; too much `Package.swift` maintenance for a solo MVP.

## Decision

Option 2. `BiteKit/` sits next to the app project and contains:

| Target | Default isolation | Imports |
|---|---|---|
| `BiteDomain` | `nonisolated` | Foundation |
| `BitePersistence` | `nonisolated` | `BiteDomain`, SwiftData, ImageIO |
| `BiteDesignSystem` | `MainActor` | SwiftUI |
| `BiteServices` (Phase 1) | `nonisolated` | `BiteDomain`, Foundation, Vision, Speech, AVFoundation, ImageIO |
| `BiteTestSupport` (Phase 1) | `nonisolated` | `BiteDomain`; linked only by test targets |

- The app target keeps the entry point, composition root, features, mascot views, assets, String Catalog, and privacy manifest.
- Only `Bite/App/` imports `BitePersistence` or `BiteServices`. `scripts/lint.sh` fails the build otherwise.
- User-facing strings stay in the app's String Catalog; package targets take text from callers, so no package needs its own localization bundle yet.
- **Amended in Phase 1:** `BiteServices` holds service implementations (Open Food Facts client, label reader and parser, description parser, analyzers, speech transcriber, image downsampler). Its protocols (`MealAnalyzing`, `ProductLookup`, `NutritionLabelReading`, `SpeechTranscribing`) live in `BiteDomain`, so features never see an implementation. HealthKit joins it in Phase 3.
- **Amended in Phase 1:** `BiteTestSupport` holds meal builders and in-memory fakes of every domain protocol, shared by package and app tests. It is never linked into the app.
- Shared settings: Swift 6 language mode, Approachable Concurrency, `MemberImportVisibility`, warnings as errors.

## Consequences

- `public` boilerplate on package APIs, documented with doc comments (`AllPublicDeclarationsHaveDocumentation`).
- Domain and persistence logic is testable without the app.
- Library modules stay `nonisolated`, which avoids most `MainActor` default-isolation pitfalls with SwiftData and `Codable`.

## Revisit when

- Build times or module count make several packages worthwhile.
- iPad, Mac, or Watch targets need a different split.
