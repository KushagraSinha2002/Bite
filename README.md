# Bite

**Bite** is an Apple-native nutrition companion that helps people notice what they eat, without guilt.

Point at a plate, describe what you had, or scan a pack. Bite proposes what it can, then you confirm it in a few seconds. The log stays on your iPhone.

<p align="center">
  <img src="docs/readme/home.png" width="220" alt="Home: Bite greets you, with Photo, Describe and Barcode, meals to log again, and today's totals.">
  <img src="docs/readme/confirm.png" width="220" alt="Confirm meal: Parle-G Biscuit from Open Food Facts, with portion, calories, macros, and Save.">
  <img src="docs/readme/diary.png" width="220" alt="Diary: meals grouped by day, with times and calorie totals.">
</p>

**Point. Confirm. Learn.**

Bite is not a diet app. There are no calorie targets, no “good” or “bad” foods, and no streaks that punish a missed day. Existing trackers are either accurate but tedious (search, weigh, type) or fast but untrustworthy (a photo that presents a guess as fact). Bite is built for people who want awareness, not restriction.

This is an iPhone app for iOS 27, headed for TestFlight, not the App Store yet. The daily logging loop (capture, confirm, diary) ships on `main`. On-device photo recognition is in progress on `phase/2-intelligence`.

## What’s in the app today

<p align="center">
  <img src="docs/readme/capture.png" width="220" alt="Capture in Photo mode. On the simulator the viewfinder is a stand-in, not a live camera.">
  <img src="docs/readme/describe.png" width="220" alt="Describe a meal in text, or speak it. Continue is in the toolbar.">
  <img src="docs/readme/label.png" width="220" alt="Label mode: a frame to photograph a nutrition panel, with Photo, Barcode, Label, Describe and Recent.">
</p>

**Home.** Bite greets you for the time of day. Photo, Describe and Barcode open capture. Meals you can log again sit in a row. Today’s calories and macros, today’s meals, and a banner if you left a meal unsaved.

**Diary.** Meals grouped by day. Open, edit, or delete any of them. Deleting a meal deletes its photo.

**Capture.** Camera; the system photo picker (Bite never asks for your whole library); typed description; on-device voice (only the text is kept, never the audio); barcode lookup in Open Food Facts; offline reading of a nutrition label; recent and saved meals. Modes switch in the same sheet.

The Photo and Label screenshots are from the iOS Simulator in Device Hub: there is no live camera, so the viewfinder is a gradient with a fork and knife. On an iPhone you see the real camera.

**What Bite fills in today.** A photo is the start of a draft: you add the foods. Describe splits what you typed or said into items and amounts, without calorie numbers. A barcode looks up the pack (local history first, then Open Food Facts). A nutrition label is read on the device. You can always type the rest.

**Confirm.** Edit the name, items, portions, and macros. Each value shows where it came from: a label, a product database, or you. Save, discard, or save as unknown.

## How we’re building it

Bite is opinionated on purpose.

- Honest over impressive: show where a number came from, never present an empty guess as fact.
- Correction is a first-class feature: editing should be faster than retaking a photo.
- Local-first: photos stay on the iPhone; analysis that can run there, does.
- Calm: no guilt, no gamified pressure.
- Apple-native: system materials and type, with Bite’s mascot and palette for identity.

Work ships in phases, each on its own branch, and merges to `main` only after that phase’s exit gate. The full list is in the [roadmap](docs/product/ROADMAP.md).

| Phase | What | Status |
|---|---|---|
| 0 Foundation | App shell, SwiftData, design system | Done |
| 1 Capture and confirm | Camera, describe, barcode, label, diary | **Done** — this is `main` |
| 2 Intelligence | On-device recognition, confidence, catalog | In progress (on `phase/2-intelligence`) |
| 3 Health and Mindful | HealthKit sync, hiding calories by default, tags | Next |
| 4 Mascot | 3D Bite; 2D ships until likeness review passes | Parallel |
| 5 Polish | Onboarding, share cards, TestFlight | After 3 and 4 |

The stack is Swift and SwiftUI on iOS 27. Meals live in SwiftData on the device. Nutrition comes from a barcode lookup, a photographed label, or what you type — not from a model inventing calories.

Why Bite exists, and what it must never become, is in [Product Direction](docs/product/PRODUCT_DIRECTION.md). Requirements live in the [MVP PRD](docs/product/MVP_PRD.md).

## Privacy

Photos and meals stay on the iPhone. The only network call in ordinary use is looking up a barcode.

## Requirements

- iPhone, iOS 27.
- Nothing on `main` needs Apple Intelligence. Barcode, labels, and typing work on any supported iPhone.

## For developers

Open `Bite.xcodeproj` and run the **Bite** scheme. Lint and tests:

```bash
scripts/lint.sh
scripts/test.sh
```

- [Architecture](docs/engineering/ARCHITECTURE.md) and [engineering standards](docs/engineering/ENGINEERING_STANDARDS.md)
- [Decisions](docs/decisions/)
- [Phase 1 packaged-food scans](docs/testing/phase-1-packaged-foods.md)
