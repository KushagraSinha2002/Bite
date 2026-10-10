# Bite MVP: Product Requirements

| | |
|---|---|
| Status | Draft v1, ready for review |
| Last updated | 2026-10-09 |
| Release target | TestFlight (no public App Store release) |
| Related | [Product Direction](PRODUCT_DIRECTION.md), [Initial Findings](../research/INITIAL_FINDINGS.md), [Roadmap](ROADMAP.md), [Architecture](../engineering/ARCHITECTURE.md) |

Requirement IDs (`CAP-1`, `CON-3`, ...) are stable. Reference them in issues, commits, and tests.

## 1. Problem

Existing trackers are either accurate but tedious (search, weigh, type) or fast but untrustworthy (photo AI that hides its uncertainty). Many also feel judgmental or cluttered. Design-conscious iPhone users lack a tracker that is fast, honest, calm, and native.

## 2. Goal

Let a user capture or describe a meal and confirm an honest calorie and macro estimate in under 15 seconds, with everything stored privately on their iPhone.

## 3. Users

- **Primary:** the founder, as the taste benchmark.
- **Testers:** friends on TestFlight, mostly Indian food eaters, plus Continental, salads, and coffee.

## 4. Scope

### In scope

- Guest-only, local-only use. No authentication.
- Capture: camera, photo library, text, voice, barcode, nutrition label, recent and saved meals.
- On-device recognition, segmentation overlay, per-component confidence.
- Multiple items in one scan; extra photos for the same scan.
- Calories and macros (protein, carbohydrates, fat).
- Dedicated beverage categories.
- Suggested tags, including Late Night.
- Mindful Mode.
- HealthKit sync.
- Local photo storage with thumbnails.
- Correction memory.
- Share card PNG.
- Interactive Bite mascot.
- Apple-only diagnostics.

### Out of scope (post-MVP)

Bite accounts and authentication, multi-device sync, data recovery, third-party cloud AI (Apple's Private Cloud Compute is an opt-in fallback, [ADR-009](../decisions/ADR-009-recognition-stack.md)), StoreKit, micronutrients, targets and goals, weight tracking (beyond an optional field), Siri and App Intents, Apple Watch, iPad and Mac, restaurant menus, receipts, CSV/JSON export, sound effects.

## 5. Devices

| ID | Requirement |
|---|---|
| DEV-1 | Runs on iPhones that support on-device Apple Intelligence, including iPhone Duo. |
| DEV-2 | Unsupported devices are not offered the app (deployment target and required capabilities). |
| DEV-3 | On LiDAR-equipped devices, depth assists portion estimation, and onboarding shows "Works best on this iPhone". |
| DEV-4 | Devices without LiDAR use RGB-only estimation with no loss of core features. |
| DEV-5 | Layouts adapt to all iPhone sizes and iPhone Duo's folded and unfolded states. No fixed-size screens. |

## 6. User journeys

### J1: First launch (guest)

```mermaid
flowchart LR
    Welcome[Meet Bite] --> FirstScan[Guided first scan]
    FirstScan --> Result[Confirmation sheet]
    Result --> Save[Save locally]
    Save --> Basics[Basic onboarding]
    Basics --> Home
```

1. Bite introduces itself (interactive).
2. The user is guided straight into a first scan. No account, no long questionnaire.
3. The full confirmation sheet appears.
4. The user saves the meal locally.
5. Brief onboarding: name (for Bite's greeting), Mindful Mode preference, optional HealthKit.
6. Bite explains what a future account will add (sync across devices, recovery after reinstall) without blocking anything.
7. A local flag records that the first guest scan is done, so the flow never repeats.

### J2: Daily photo log

Home → Capture → photo → analysis (small Bite with magnifying glass) → confirmation sheet → Save → Home updates.

### J3: Repeat meal

Home → recent/saved meal → adjust portion → Save. Target: under 10 seconds.

### J4: Low confidence

Analysis → confidence overlay highlights uncertain regions → Bite: "I'm least certain about the sauce and the rice portion." → user corrects or adds another angle → confirms → Save.

### J5: Packaged food

Capture → barcode or label → values taken directly from the label/database → confirm serving count → Save.

## 7. Functional requirements

### 7.1 Capture

| ID | Requirement | Acceptance criteria |
|---|---|---|
| CAP-1 | Camera capture | Opens to a live camera within 1 second of tapping Capture on supported devices. |
| CAP-2 | Photo library | Uses the system photo picker; no full library permission is requested. |
| CAP-3 | Text entry | "2 dosa with sambar and chutney" produces a structured estimate. |
| CAP-4 | Voice entry | Transcribed on-device with Apple Speech where supported; only the text is stored, never audio. |
| CAP-5 | Barcode | Detected barcode is looked up in a public food database; nutrition comes from the product record, not AI. |
| CAP-6 | Nutrition label | OCR reads label values directly, offline; user confirms serving size. |
| CAP-7 | Recent and saved meals | One tap re-logs a previous meal with editable portion. |
| CAP-8 | Capture modes switch without leaving the capture screen. | Mode switch under 300 ms; no state lost. |

> **Phase 1 note (CAP-3):** until on-device intelligence arrives in Phase 2, text entry is split into items by a deterministic parser ("2 dosa with sambar and chutney" becomes three items with quantities). Items carry no invented numbers; the user enters values or leaves them empty.
>
> **Phase 2 note (CAP-3):** with Apple Intelligence on, Foundation Models parses the description into items, quantities and units, and each item's values come from the food catalog. The model never produces numbers for nutrition. Without Apple Intelligence, the Phase 1 parser stays.

### 7.2 Recognition and confidence

| ID | Requirement | Acceptance criteria |
|---|---|---|
| REC-1 | On-device recognition | Analysis runs with no network connection (except barcode lookup). |
| REC-2 | Segmentation overlay | Detected food regions are tinted by confidence; the overlay never implies pixel-level precision. |
| REC-3 | Per-component confidence | Each item shows identity and portion confidence, e.g. "Rice: high identity, low portion". |
| REC-4 | Multiple items | When several foods are detected, the user sees cropped previews with names and checkboxes and selects what to log. Unrelated items (e.g. a cake next to a dosa) can be excluded. |
| REC-5 | Additional angle | Offered **only** when it could raise confidence. After capture, the user chooses: replace the estimate or merge the evidence. |
| REC-6 | Portion units | Grams or millilitres shown only at high confidence; otherwise natural portions ("about one medium bowl"). |
| REC-7 | Portion aids | Depth on LiDAR devices, remembered plates and cups, presets, manual adjustment. No reference object required. |
| REC-8 | No food detected | Friendly message, e.g. "I couldn't get a clear look at the food. The image may be too dark or the meal partly covered." Actions: Retake, Choose another photo, Describe meal, Save as unknown. Never a raw error. |
| REC-9 | Benchmark | Accuracy is measured on a weighed-meal set covering Indian, Continental, salads, and coffee before TestFlight. |

> **Phase 2 note (REC-1):** recognition runs on the device with Foundation Models and Core AI ([ADR-009](../decisions/ADR-009-recognition-stack.md)). If the user turns on the Private Cloud Compute option in Settings (off by default), a low-confidence photo may get a second look from Apple's Private Cloud Compute while online. It returns food names and counts only; nutrition values always come from Bite's food catalog ([ADR-010](../decisions/ADR-010-nutrition-source.md)), and such items are marked.

### 7.3 Confirmation sheet

| ID | Requirement | Acceptance criteria |
|---|---|---|
| CON-1 | Contents | Dish name, detected items, editable portion, confidence, calories (unless hidden), macro bullets, notes, meal time, tags, HealthKit toggle, Save, Discard. |
| CON-2 | Low confidence | Save requires an explicit confirmation step when overall confidence is low. |
| CON-3 | Manual macro edit | Calories and macros are editable; edited values are marked as user-entered. |
| CON-4 | Unknown meal | A meal can be saved as "Unknown" with a photo, note, and optional manual values. |
| CON-5 | Discard | Discarding removes the photo and any temporary data. |
| CON-6 | Speed | A repeat meal can be confirmed in under 15 seconds (median, measured in testing). |
| CON-7 | Provenance | Each value shows its source: label, database, estimate, or user. |

> **Clarifications:**
>
> - **CON-1:** the per-meal HealthKit toggle ships with HealthKit sync in Phase 3. Until then, new meals take their sync flag from the global preference, which is off (HK-1).
> - **CON-7:** provenance is derived per value. A value equal to the item's original source value keeps that source (label, database or estimate); a value the user changed shows as "You".

### 7.4 Tags and beverages

| ID | Requirement | Acceptance criteria |
|---|---|---|
| TAG-1 | Suggested meal tags | Breakfast, lunch, dinner, snack suggested from time; user can change or add. |
| TAG-2 | Late Night | Meals logged between 00:00 and 04:00 are suggested the "Late Night" tag. The day itself resets at midnight. |
| TAG-3 | Remembered servings | Frequently used plates, cups, and serving sizes appear as suggested tags. |
| TAG-4 | Beverages | Water, tea, coffee, alcohol, and other drinks are a dedicated category with drink-appropriate sizes. |

### 7.5 Diary and home

| ID | Requirement | Acceptance criteria |
|---|---|---|
| HOM-1 | Layout | Bite at top-center; scrolling content below: capture entry, today's meals, macro summary, recent trends. |
| HOM-2 | Greeting | Bite greets the user by name with context ("wondering what you'd like for lunch today?"). |
| HOM-3 | Day view | Meals grouped by day, resetting at midnight. |
| HOM-4 | Edit and delete | Any saved meal can be edited or deleted. |
| HOM-5 | Trends | Simple daily and weekly macro trends. No targets. |

### 7.6 Mindful Mode

| ID | Requirement | Acceptance criteria |
|---|---|---|
| MIN-1 | Setting | Show calories / Hide calories by default. Chosen during onboarding, changeable in Settings. |
| MIN-2 | Per-meal reveal | A hidden meal offers "Reveal estimate" for that meal only. |
| MIN-3 | Macros | Option to also hide macro quantities. |
| MIN-4 | Leak prevention | Hidden calories never appear in widgets, notifications, share cards (unless toggled for that card), or Bite's speech. |
| MIN-5 | No pressure | Bite never prompts the user to reveal calories. |

### 7.7 HealthKit

| ID | Requirement | Acceptance criteria |
|---|---|---|
| HK-1 | Default off | Global "Sync meals with Apple Health" is off until the user enables it. |
| HK-2 | Permission in context | Permission is requested when the user enables sync, not at launch. |
| HK-3 | Per-meal toggle | The confirmation sheet shows a per-meal toggle defaulting to the global setting. |
| HK-4 | Immediate write | Calories and macros are written right after Save. |
| HK-5 | Update on edit | Editing a synced meal replaces its HealthKit samples. No duplicates. |
| HK-6 | Delete on removal | Deleting a meal deletes its Bite-owned samples. |
| HK-7 | Graceful denial | Bite works fully when access is denied, and explains how to enable it. |

### 7.8 Storage and privacy

| ID | Requirement | Acceptance criteria |
|---|---|---|
| STO-1 | Local only | All data is stored on the device. No Bite server. |
| STO-2 | Photos | The original is kept while the meal exists; a compressed thumbnail is used in lists. |
| STO-3 | Deletion | Deleting a meal deletes its original and thumbnail immediately. |
| STO-4 | Correction memory | Learned preferences (usual portions, plates, coffee orders) persist after meal deletion; no photos or meal records are kept. Settings offers "Reset Bite's learning". |
| STO-5 | Guest flag | The first-scan-completed flag persists locally. |
| STO-6 | Account education | Bite explains, without blocking, that a future account will enable multi-device availability and recovery. |
| STO-7 | Privacy manifest | Required privacy manifest and accurate App Privacy details. |

### 7.9 Sharing

| ID | Requirement | Acceptance criteria |
|---|---|---|
| SHR-1 | Share card | A branded PNG with the meal photo, dish name, macros, and Bite. |
| SHR-2 | Preview | A preview screen with toggles before sharing. |
| SHR-3 | Mindful | Calories hidden if Mindful Mode hides them, with a toggle to include them on this card. |
| SHR-4 | Metadata | Location and camera metadata are stripped from the exported image. |
| SHR-5 | Destinations | System share sheet, including Save to Photos. |

### 7.10 Mascot

| ID | Requirement | Acceptance criteria |
|---|---|---|
| MAS-1 | Interactive | On Home, onboarding, and (future) account screens: touch deformation, drag, spring return, squash and stretch, eye tracking, blink. |
| MAS-2 | Contextual | Small non-interactive presence elsewhere: floating, thinking, scanning with magnifying glass, joy. |
| MAS-3 | Time and scenario | Expression variants by time of day and situation. |
| MAS-4 | Absent where dense | Not shown on dense forms, settings, Health permission screens, or analytics. |
| MAS-5 | Motion control | Static under system Reduce Motion; "Reduce Bite animations" setting stops autonomous movement. |
| MAS-6 | Voice | First person, following the voice rules in [Product Direction](PRODUCT_DIRECTION.md#8-bite-the-mascot). |
| MAS-7 | Performance | Mascot rendering pauses offscreen; budgets in [Mascot Principles](../design/MASCOT_PRINCIPLES.md). |

### 7.11 Profile

| ID | Requirement | Acceptance criteria |
|---|---|---|
| PRO-1 | Name | Used for Bite's greeting. Optional. |
| PRO-2 | Weight | Optional field for future insights. Nothing is gated on it. |

## 8. Non-functional requirements

| ID | Requirement |
|---|---|
| NFR-1 | Photo analysis returns a result within 3 seconds on supported devices (p90). |
| NFR-2 | Crash-free sessions of at least 99.5% during TestFlight. |
| NFR-3 | Full VoiceOver support for all core flows. |
| NFR-4 | Dynamic Type up to the largest accessibility size without truncating critical data. |
| NFR-5 | All text in String Catalogs; English at launch, localizable later. |
| NFR-6 | Cold launch to interactive Home under 1.5 seconds. |
| NFR-7 | App download size reported every build; mascot assets within budget. |

## 9. Analytics and diagnostics

Apple-only tooling: Xcode Organizer, MetricKit, TestFlight feedback. No third-party SDKs.

Local events tracked for TestFlight review (on-device only, exported manually by testers if they choose): capture started by mode, analysis result confidence, correction made, additional angle used, save, discard, time-to-confirm, HealthKit enabled, Mindful Mode state.

## 10. Release gates (TestFlight)

1. All in-scope requirements meet their acceptance criteria.
2. Recognition benchmark published internally with error by cuisine group.
3. Median repeat-meal confirm time under 15 seconds in founder testing.
4. HealthKit sync verified with no duplicates across create, edit, and delete.
5. Mindful Mode leak check passes across every surface.
6. Accessibility audit passes (VoiceOver, Dynamic Type, Reduce Motion).
7. Mascot profiled on the oldest supported device: no thermal warnings in a 10-minute session.
8. No crashes in a full regression pass.

## 11. Risks

See [Initial Findings §11](../research/INITIAL_FINDINGS.md#11-open-risks). The highest risk is food recognition, since Apple ships no food model. Phase 2 starts with a spike to de-risk it.

## 12. Open decisions

- Food model choice and size budget (Phase 2 spike).
- Barcode database selection and licensing.
- Nutrition composition database for Indian dishes.
- RealityKit vs Rive for the everyday mascot ([ADR-002](../decisions/ADR-002-mascot-rendering.md)).
