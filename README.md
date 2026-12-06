# Bite

**Bite** is an Apple-native nutrition companion that helps people notice what they eat, without guilt.

Point at a plate, describe what you had, or scan a pack. Bite proposes an honest estimate. You confirm it in a few seconds. Meals stay on your iPhone. Photo recognition, when you allow it, sends a copy of the meal photo to Google Gemini.

<p align="center">
  <img src="docs/readme/home.png" width="220" alt="Home: Bite greets you, with Photo, Describe and Barcode, meals to log again, and today's totals.">
  <img src="docs/readme/confirm.png" width="220" alt="Confirm meal: Roti and Dal with identity and portion confidence, catalog calories, and Save.">
  <img src="docs/readme/diary.png" width="220" alt="Diary: meals grouped by day, with times and calorie totals.">
</p>

**Point. Confirm. Learn.**

Bite is not a diet app. There are no calorie targets, no “good” or “bad” foods, and no streaks that punish a missed day. Existing trackers are either accurate but tedious (search, weigh, type) or fast but untrustworthy (a photo that presents a guess as fact). Bite is built for people who want awareness, not restriction.

This is an iPhone app for iOS 27, headed for TestFlight, not the App Store yet. The daily logging loop (capture, confirm, diary) is in place. Photo recognition with Gemini is on `phase/2-intelligence`.

## What’s in the app today

<p align="center">
  <img src="docs/readme/capture.png" width="220" alt="Capture in Photo mode. On the simulator the viewfinder is a stand-in, not a live camera.">
  <img src="docs/readme/describe.png" width="220" alt="Describe a meal in text, or speak it. Continue is in the toolbar.">
  <img src="docs/readme/settings.png" width="220" alt="Settings: hide calories, reduce Bite’s animations, and recognise photos with Gemini.">
</p>

**Home.** Bite greets you for the time of day. Photo, Describe and Barcode open capture. Meals you can log again sit in a row. Today’s calories and macros, today’s meals, and a banner if you left a meal unsaved.

**Diary.** Meals grouped by day. Open, edit, or delete any of them. Deleting a meal deletes its photo.

**Capture.** Camera; the system photo picker (Bite never asks for your whole library); typed description; on-device voice (only the text is kept, never the audio); barcode lookup in Open Food Facts; offline reading of a nutrition label; recent and saved meals. Modes switch in the same sheet.

The Photo screenshot is from the iOS Simulator in Device Hub: there is no live camera, so the viewfinder is a gradient with a fork and knife. On an iPhone you see the real camera, with LiDAR depth on Pro models.

**Recognition.** After you allow it, Bite sends the meal photo to Google Gemini to name foods and portions. If the food is in Bite’s catalog, calories and macros come from that catalog (USDA). If it is not, Gemini’s own estimate is used and marked “AI estimate”. Several foods go through a selection step first. Each item shows identity and portion confidence. Grams appear only when the portion is sure; otherwise you see “About …”. Another angle is offered only when it could help. Saving a low-confidence new meal asks first. LiDAR can measure a single uncounted food.

If Gemini is off, offline, or at today’s limit, Bite tries Apple Intelligence on the device when it is available. Barcode, labels, and typing always work.

**Confirm.** Edit the name, items, portions, and macros. Each value shows where it came from: a label, a product database, the catalog, an AI estimate, or you. Save or discard.

**Settings.** Hide calories everywhere. Reduce Bite’s animations (Bite also stays still when Reduce Motion is on). Turn photo recognition with Gemini on or off.

## How we’re building it

Bite is opinionated on purpose.

- Honest over impressive: show confidence, never present an estimate as fact.
- Correction is a first-class feature: editing should be faster than retaking a photo.
- Local-first meals: the log stays on the iPhone. Photo recognition is opt-in and explained.
- Calm: no guilt, no gamified pressure.
- Apple-native: system materials and type, with Bite’s mascot and palette for identity.

Work ships in phases, each on its own branch, and merges to `main` only after that phase’s exit gate. The full list is in the [roadmap](docs/product/ROADMAP.md).

| Phase | What | Status |
|---|---|---|
| 0 Foundation | App shell, SwiftData, design system | Done |
| 1 Capture and confirm | Camera, describe, barcode, label, diary | Done |
| 2 Intelligence | Gemini recognition, confidence, catalog | **Now** — in the app, waiting on a week of real use |
| 3 Health and Mindful | HealthKit sync, hiding calories by default, tags | Next |
| 4 Mascot | 3D Bite; 2D ships until likeness review passes | Parallel |
| 5 Polish | Onboarding, share cards, TestFlight | After 3 and 4 |

The stack is Swift and SwiftUI on iOS 27. Meals live in SwiftData on the device. Nutrition prefers a cited food catalog. Photo names come from Gemini, with on-device Foundation Models as a fallback. We are not training a custom model on anyone’s photos.

Why Bite exists, and what it must never become, is in [Product Direction](docs/product/PRODUCT_DIRECTION.md). Requirements live in the [MVP PRD](docs/product/MVP_PRD.md).

## Privacy

Meals stay on the iPhone. The usual network call is looking up a barcode. If you allow photo recognition, a copy of that meal photo is sent to Google Gemini. On Gemini’s free tier, Google may use the photo to improve its models. You can turn this off in Settings. Barcode, labels and typing do not send photos.

## Requirements

- iPhone, iOS 27.
- Photo recognition with Gemini needs a network connection. Apple Intelligence is optional (used when Gemini is off). Barcode, labels, and typing work without either.

## For developers

Open `Bite.xcodeproj` and run the **Bite** scheme. Copy `Config.example.xcconfig` to `Config.xcconfig` and fill in the Supabase URL and publishable key (see [supabase/README.md](supabase/README.md)). Lint, tests, and a TestFlight upload from this Mac:

```bash
scripts/lint.sh
scripts/test.sh
scripts/release.sh
```

- [Architecture](docs/engineering/ARCHITECTURE.md) and [engineering standards](docs/engineering/ENGINEERING_STANDARDS.md)
- [Decisions](docs/decisions/)
- [Phase 2 benchmark protocol](docs/testing/phase-2-benchmark-protocol.md) (optional after TestFlight)

## License

Bite is proprietary software. Copyright (c) 2026 Kushagra Sinha. All rights reserved. See [LICENSE](LICENSE).

Third-party data and models keep their own licences:

- USDA FoodData Central (the catalog's nutrition source) is public domain.
- Open Food Facts data is licensed under ODbL and credited in the app.
- The CLIP ViT-B/32 model is MIT-licensed.

See [docs/research/SOURCES.md](docs/research/SOURCES.md) for the exact sources.
