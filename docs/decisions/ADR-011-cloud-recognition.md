# ADR-011: Cloud photo recognition with Gemini

- Status: Accepted. Amends [ADR-001](ADR-001-on-device-ai.md) and [ADR-009](ADR-009-recognition-stack.md).
- Date: 2026-10-17

## Context

ADR-009's exit gate required a 40-meal weighed pilot, then 150+ meals, before photo recognition could merge to `main`. Weighing meals by hand was blocking a TestFlight MVP. On-device Foundation Models also need Apple Intelligence, which not every iPhone has.

The MVP should recognise a plate from a photo without a kitchen scale. Photos leaving the device is a privacy trade-off that has to be explicit.

## Options considered

1. **Keep the weighed gate.** Honest calibration, but the product stays stuck.
2. **Ship without AI.** Barcode, label and typing only. Fast, but the core promise is missing.
3. **Gemini Flash through a Supabase Edge Function.** A photo goes to Google; names and portions come back. The Gemini key stays on the server. Nutrition still prefers Bite's catalog.
4. **Firebase AI Logic.** Official Gemini path for iOS, but adds Firebase to an Apple-only app.
5. **API key in the app.** Fine only for a build that never leaves the owner's phone.

## Decision

- **Gemini Flash** names foods and estimates portions and per-100 g values. The current default model is `gemini-3.5-flash-lite` (overridable with `GEMINI_MODEL`).
- **A Supabase Edge Function** (`recognize-meal`) holds `GEMINI_API_KEY`. The app sends the project's **publishable key** as `apikey`. JWT verification is off because publishable keys are not JWTs; the function compares the header to `BITE_PUBLISHABLE_KEY`.
- **Nutrition:** catalog match → USDA values for Gemini's grams or count. No match → Gemini's per-100 g estimate, badge "AI estimate" (`Provenance.modelEstimate`).
- **Consent:** a one-time sheet before the first photo is sent. Settings has "Recognise photos with Gemini". Off means on-device recognition, then a draft.
- **Fallback:** Gemini, then `OnDevicePhotoRecognizer` (Apple Intelligence / CLIP), then today's draft-only photo.
- **Free Gemini tier.** Google may use the photos to improve its models. The sheet and Settings say so. The privacy manifest declares Photos for app functionality, not linked, no tracking.
- **Daily cap:** 50 photos per install (`X-Bite-Install`), stored in `recognition_quota`. A 429 becomes `AnalysisError.dailyLimitReached`.
- **Private Cloud Compute** stays in the code, off in live builds (`secondLook: nil`), until the entitlement exists.
- **The weighed benchmark** is optional after TestFlight, not an MVP gate.

## Consequences

- Photos of meals leave the iPhone when the user allows it.
- A network connection is required for Gemini. Offline photos fall back to on-device or a blank draft.
- Someone who copies the publishable key can spend the free Gemini quota. App Attest can come later.
- Local TestFlight uploads replace automatic Xcode Cloud PR checks; Xcode Cloud Release is manual only.

## Revisit when

- TestFlight users complain about names or calories.
- Google's free tier or training policy changes.
- Bite can afford Gemini pay-as-you-go (no training on photos).
- App Attest is worth adding.
