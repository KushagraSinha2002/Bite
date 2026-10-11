# Bite

**Bite** is an Apple-native nutrition companion that helps people notice what they eat, without guilt.

Point at a plate, describe what you had, or scan a pack. Bite proposes an honest estimate. You confirm it in a few seconds. The log stays on your iPhone.

<p align="center">
  <img src="docs/readme/home.png" width="220" alt="Home: Bite greets you, with Photo, Describe and Barcode, meals to log again, and today's totals.">
  <img src="docs/readme/confirm.png" width="220" alt="Confirm meal: Roti and Dal with identity and portion confidence, catalog calories, and Save.">
  <img src="docs/readme/diary.png" width="220" alt="Diary: meals grouped by day, with times and calorie totals.">
</p>

**Point. Confirm. Learn.**

Bite is not a diet app. There are no calorie targets, no “good” or “bad” foods, and no streaks that punish a missed day. Existing trackers are either accurate but tedious (search, weigh, type) or fast but untrustworthy (a photo that presents a guess as fact). Bite is built for people who want awareness, not restriction.

This is an iPhone app for iOS 27, headed for TestFlight, not the App Store yet. The daily logging loop (capture, confirm, diary) is in place. On-device photo recognition is in the app on `phase/2-intelligence` and waits on a weighed-meal benchmark before it lands on `main`.

## What’s in the app today

<p align="center">
  <img src="docs/readme/capture.png" width="220" alt="Capture in Photo mode. On the simulator the viewfinder is a stand-in, not a live camera.">
  <img src="docs/readme/describe.png" width="220" alt="Describe a meal in text, or speak it. Continue is in the toolbar.">
  <img src="docs/readme/settings.png" width="220" alt="Settings: hide calories, and reduce Bite’s animations.">
</p>

**Home.** Bite greets you for the time of day. Photo, Describe and Barcode open capture. Meals you can log again sit in a row. Today’s calories and macros, today’s meals, and a banner if you left a meal unsaved.

**Diary.** Meals grouped by day. Open, edit, or delete any of them. Deleting a meal deletes its photo.

**Capture.** Camera; the system photo picker (Bite never asks for your whole library); typed description; on-device voice (only the text is kept, never the audio); barcode lookup in Open Food Facts; offline reading of a nutrition label; recent and saved meals. Modes switch in the same sheet.

The Photo screenshot is from the iOS Simulator in Device Hub: there is no live camera, so the viewfinder is a gradient with a fork and knife. On an iPhone you see the real camera, with LiDAR depth on Pro models.

**Recognition, on the device.** With Apple Intelligence, Bite names foods and portions from its food catalog. The model never invents calorie numbers. Several foods go through a selection step first. Each item shows identity and portion confidence. Grams appear only when the portion is sure; otherwise you see “About …”. Another angle is offered only when it could help; you then replace the estimate or merge it. Saving a low-confidence new meal asks first. LiDAR can measure a single uncounted food. Without Apple Intelligence, barcode, label, and typing still work.

Private Cloud Compute is built as an opt-in second look and stays off until the entitlement is added, so Settings does not show that toggle yet. Soft region tints on the photo need an optional CLIP model that is not bundled yet.

**Confirm.** Edit the name, items, portions, and macros. Each value shows where it came from: a label, a product database, an estimate, or you. Save or discard.

**Settings.** Hide calories everywhere. Reduce Bite’s animations (Bite also stays still when Reduce Motion is on).

## How we’re building it

Bite is opinionated on purpose.

- Honest over impressive: show confidence, never present an estimate as fact.
- Correction is a first-class feature: editing should be faster than retaking a photo.
- Local-first: analysis runs on the iPhone by default; photos stay there.
- Calm: no guilt, no gamified pressure.
- Apple-native: system materials and type, with Bite’s mascot and palette for identity.

Work ships in phases, each on its own branch, and merges to `main` only after that phase’s exit gate. The full list is in the [roadmap](docs/product/ROADMAP.md).

| Phase | What | Status |
|---|---|---|
| 0 Foundation | App shell, SwiftData, design system | Done |
| 1 Capture and confirm | Camera, describe, barcode, label, diary | Done |
| 2 Intelligence | On-device recognition, confidence, catalog | **Now** — in the app, waiting on a 40-meal pilot, then 150+ weighed meals |
| 3 Health and Mindful | HealthKit sync, hiding calories by default, tags | Next |
| 4 Mascot | 3D Bite; 2D ships until likeness review passes | Parallel |
| 5 Polish | Onboarding, share cards, TestFlight | After 3 and 4 |

The stack is Swift and SwiftUI on iOS 27. Meals live in SwiftData on the device. Nutrition comes from a cited food catalog, not from a model. Recognition uses Apple’s on-device Foundation Models (and Core AI when the CLIP asset is present). We are not training a custom model on anyone’s photos.

Why Bite exists, and what it must never become, is in [Product Direction](docs/product/PRODUCT_DIRECTION.md). Requirements live in the [MVP PRD](docs/product/MVP_PRD.md).

## Privacy

Photos and meals stay on the iPhone. The only network call in ordinary use is looking up a barcode. If you later turn on Private Cloud Compute, a low-confidence photo can go to Apple’s servers for names and counts only; nutrition still comes from Bite’s catalog.

## Requirements

- iPhone, iOS 27.
- Photo recognition needs Apple Intelligence (iPhone 15 Pro and later). Barcode, labels, and typing do not.

## For developers

Open `Bite.xcodeproj` and run the **Bite** scheme. Lint and tests:

```bash
scripts/lint.sh
scripts/test.sh
```

- [Architecture](docs/engineering/ARCHITECTURE.md) and [engineering standards](docs/engineering/ENGINEERING_STANDARDS.md)
- [Decisions](docs/decisions/)
- [Phase 2 benchmark protocol](docs/testing/phase-2-benchmark-protocol.md)
