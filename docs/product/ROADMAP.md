# Bite MVP Roadmap

| | |
|---|---|
| Status | Draft v1 |
| Last updated | 2026-10-09 |
| Principle | Quality over hurry. A phase finishes when its exit gate passes, not on a date. |
| Related | [MVP PRD](MVP_PRD.md), [Architecture](../engineering/ARCHITECTURE.md), [Engineering Standards](../engineering/ENGINEERING_STANDARDS.md) |

## Overview

```mermaid
flowchart LR
    P0[Phase0_Foundation] --> P1[Phase1_CaptureConfirm]
    P1 --> P2[Phase2_Intelligence]
    P2 --> P3[Phase3_HealthMindful]
    P3 --> P5[Phase5_PolishTestFlight]
    P0 --> P4[Phase4_BiteMascot]
    P4 --> P5
```

Phase 4 (mascot) runs in parallel from Phase 0 onward, because Blender iteration doesn't block app code. The Phase 2 recognition spike can start early too: it's the highest-risk work.

Each phase lists its branch, PRD requirement IDs, deliverables, and an exit gate. Each phase is built on its `phase/<n>-<slug>` branch and merged into `main` only after its exit gate passes ([Engineering Standards §10](../engineering/ENGINEERING_STANDARDS.md#10-git-workflow)).

---

## Phase 0: Foundation

**Branch:** `phase/0-foundation`

**Goal:** a clean, scalable skeleton so every later feature lands in the right place.

**Deliverables**

- New project structure per [Architecture](../engineering/ARCHITECTURE.md): app target (`App`, `Features`, `Mascot`, `Resources`) plus the local package `BiteKit` (`BiteDomain`, `BitePersistence`, `BiteDesignSystem`) per [ADR-005](../decisions/ADR-005-modularization.md).
- Swift 6 strict concurrency, iOS 27.0 deployment target ([ADR-006](../decisions/ADR-006-device-eligibility.md)), iPhone-only target.
- Design system tokens from [Product Direction §9](PRODUCT_DIRECTION.md#9-visual-direction): colors (light/dark), typography, spacing, macro colors, speech bubble.
- Domain models: `Meal`, `MealItem`, `Nutrition`, `MealPhoto`, `HealthSyncRecord`, `LearnedPreference`.
- SwiftData versioned schema and `MealStoring` implementation, with an in-memory preview container.
- `PhotoStore` (original + thumbnail, delete together).
- App shell: `TabView` (Home, Diary), `NavigationStack` per tab, placeholder screens.
- Tooling: Apple `swift-format` (no SwiftLint), Swift Testing targets, XCUITest target, shared scheme and test plan, Xcode Cloud workflows, PR template, `.gitignore` for `xcuserdata`.
- Retire the callback-only onboarding prototype; keep mascot images as references.

**Exit gate**

- App builds with zero warnings; CI green.
- Domain and storage unit tests pass, including meal + photo deletion.
- Light/dark previews for every placeholder screen.

---

## Phase 1: Capture and Confirm

**Branch:** `phase/1-capture-confirm`

**Goal:** a full manual-first logging loop working end to end, before any AI.

**PRD:** CAP-1 to CAP-8, CON-1, CON-3 to CON-7, HOM-1, HOM-3, HOM-4, STO-1 to STO-3, REC-8.

**Deliverables**

- Capture screen: camera, photo library (system picker), text, voice (on-device Speech, text only), barcode (one `AVCaptureSession` with a metadata output plus Open Food Facts lookup, [ADR-007](../decisions/ADR-007-barcode-database.md) and [ADR-008](../decisions/ADR-008-capture-stack.md)), nutrition label OCR (Vision, offline), recent/saved meals.
- `MealAnalyzing` protocol with a stub analyzer (returns editable drafts) so the UI is built against the real interface. Text entry uses a deterministic parser; structured parsing with Foundation Models arrives in Phase 2 (CAP-3).
- Confirmation sheet with every field from CON-1 except the HealthKit toggle (Phase 3, with sync), manual macro editing, derived per-value provenance badges, Save, Discard.
- Extras: saved meals (favourites), unsaved-meal recovery, removing a photo while editing, and a library photo's capture time as the meal time.
- Unknown meal saving.
- Friendly failure states with Retake, Choose another photo, Describe meal, Save as unknown.
- Home: scrolling feed with today's meals; Diary grouped by day (midnight reset); edit and delete.

**Exit gate**

- Barcode and label paths produce correct values for 20 test products (including Indian packaged foods).
- A repeat meal is confirmed in under 15 seconds.
- UI tests cover capture → confirm → save → edit → delete.

---

## Phase 2: Intelligence

**Branch:** `phase/2-intelligence`

**Goal:** honest on-device recognition for the launch cuisine set.

**PRD:** REC-1 to REC-7, REC-9, CON-2, CAP-3 (structured parsing).

**Deliverables**

- **Spike first (can begin during Phase 0):**
  - Build the weighed-meal benchmark: a 40-meal pilot, then at least 150 photographed meals across Indian, Continental, salads, and coffee, with weights and reference nutrition ([protocol](../testing/phase-2-benchmark-protocol.md)).
  - Compare recognizers on the pilot with the Evaluations framework: Foundation Models vision, Foundation Models plus CLIP on Core AI, CLIP alone, and Private Cloud Compute as an upper bound (accuracy, size, latency on the iPhone 15 Pro Max).
  - Choose a nutrition composition source with acceptable licensing and Indian dish coverage.
  - Record the outcome in [ADR-009](../decisions/ADR-009-recognition-stack.md) (recognition stack, amends ADR-001) and [ADR-010](../decisions/ADR-010-nutrition-source.md) (nutrition source).
- Production pipeline behind `MealAnalyzing`: Foundation Models vision and Core AI recognition, Vision regions, portion estimation (LiDAR depth where available, counts, containers and natural portions otherwise), deterministic lookup in the food catalog.
- Private Cloud Compute as an opt-in second look for low-confidence photos (names and counts only, off by default), with a first Settings screen for the toggle, calorie hiding and Bite's animations.
- Foundation Models text parsing for text and voice descriptions (never generates nutrition numbers).
- Confidence model: per-item identity and portion confidence, overall confidence.
- Segmentation overlay tinted by confidence; Bite's "least certain about..." summary.
- Multi-item selection with cropped previews and checkboxes.
- Additional-angle capture, shown only when it could help, with replace-or-merge choice.
- Low-confidence confirmation step before saving.

**Exit gate**

- Benchmark report published internally: identification accuracy and calorie error by cuisine group.
- p90 analysis latency under 3 seconds on the oldest supported device.
- Confidence is calibrated: low-confidence items have measurably higher error than high-confidence ones.

---

## Phase 3: Health and Mindful

**Branch:** `phase/3-health-mindful`

**Goal:** the features that make Bite trustworthy and calm.

**PRD:** HK-1 to HK-7, MIN-1 to MIN-5, TAG-1 to TAG-4, STO-4, HOM-5.

**Deliverables**

- HealthKit sync per [ADR-004](../decisions/ADR-004-healthkit-sync.md): global and per-meal toggles, immediate write, replace on edit, delete on removal.
- Mindful Mode: default hidden, per-meal reveal, optional macro hiding, leak prevention across all surfaces.
- Dedicated beverage categories with drink sizes.
- Suggested tags: meal type from time, Late Night (00:00-04:00), remembered plates, cups, and servings.
- Correction memory (`LearnedPreference`) with "Reset Bite's learning".
- Simple daily and weekly macro trends (no targets).

**Exit gate**

- HealthKit: no duplicates across 50 create/edit/delete cycles in testing.
- Mindful Mode leak check passes on every screen, share card, and mascot line.
- Correction memory measurably reduces edits on repeated meals.

---

## Phase 4: Bite Mascot (parallel track)

**Branch:** `phase/4-bite-mascot`

**Goal:** a premium, touchable, accessible Bite.

**PRD:** MAS-1 to MAS-7, HOM-2.

**Deliverables**

- **Fidelity target:** the 3D Bite must match the 2D reference art in `Art/Bite3D/References/` in shape and expression. If it doesn't, it doesn't ship. v001 is a pipeline proof only; founder review found it reads as a generic dumpling, not Bite.
- **Until 3D matches:** Phases 0-3 use the existing 2D mascot PNGs, with SwiftUI float, squash and stretch.
- **Art track (Blender, `Art/Bite3D/`):**
  - v001: pipeline proof. Procedural base, 7 shape keys, USDZ export validated. Rejected on likeness.
  - v002: likeness rebuild. Silhouette traced from the reference outline; deeper four-scallop bite; recessed eye sockets with sclera crescent and glowing amber iris; soft matte subsurface "gummy" material instead of glossy plastic; baked color and blush texture. Must pass a side-by-side review against the references before any expression work.
  - v003: expression set (greet, curious, thinking, joy, reassure, sleepy) and dance/spin-jump clips.
  - v004: accessories and variants (magnifying glass, espresso cup, time-of-day looks).
  - Static PNG renders from the same source for small placements and Reduce Motion.
- **App track (`Mascot` module):**
  - RealityKit view for SwiftUI loading the USDZ.
  - Touch-driven damped-spring deformation using the shape keys (tap dent, drag stretch, squash on press, wobble).
  - Eye tracking and blink.
  - State machine and placement by screen per [Mascot Principles](../design/MASCOT_PRINCIPLES.md).
  - Speech bubble with personalized first-person messages.
  - Reduce Motion and "Reduce Bite animations" fallbacks.
- Decide [ADR-002](../decisions/ADR-002-mascot-rendering.md) based on measurements.

**Exit gate**

- Founder approves look and feel on device.
- No thermal warning in a 10-minute session; mascot assets within the 10-20 MB budget.
- VoiceOver and Reduce Motion behavior verified.

---

## Phase 5: Polish and TestFlight

**Branch:** `phase/5-polish-testflight`

**Goal:** ship a build friends will want to use daily.

**PRD:** J1 onboarding, SHR-1 to SHR-5, STO-5, STO-6, PRO-1, PRO-2, DEV-1 to DEV-5, NFR-1 to NFR-7, release gates.

**Deliverables**

- Onboarding: Meet Bite → guided first scan → confirmation → save → basics (name, Mindful Mode, optional HealthKit) → account education (non-blocking); first-scan flag.
- "Works best on this iPhone" message on LiDAR devices.
- Share card PNG with preview, calorie toggle, metadata stripping.
- iPhone Duo layouts (folded and unfolded) and full Dynamic Type pass.
- Accessibility audit, performance pass (launch, analysis, memory, energy).
- Privacy manifest, purpose strings, App Privacy details.
- MetricKit diagnostics and TestFlight feedback prompts.
- Internal then external TestFlight distribution.

**Exit gate:** every release gate in [MVP PRD §10](MVP_PRD.md#10-release-gates-testflight).

---

## After the MVP

In rough priority order, informed by TestFlight feedback:

1. Bite accounts, multi-device sync, recovery.
2. Cloud AI fallback via a Bite backend.
3. Monetization (StoreKit) with honest pricing.
4. Siri and App Intents, widgets, Live Activities.
5. Micronutrients.
6. Apple Watch, iPad, Mac.
7. Restaurant menus and receipts.

## Immediate next steps

1. Review the docs and the v001 Bite renders; give feedback on the character.
2. Phase 0 is in progress on `phase/0-foundation`.
3. In parallel, begin the Phase 2 benchmark: photograph and weigh everyday meals.
