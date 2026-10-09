# ADR-006: Device eligibility and deployment target

- Status: Accepted (App Store capability decision pending, see below)
- Date: 2026-10-09

## Context

The MVP targets iPhones that support on-device Apple Intelligence (PRD DEV-1, DEV-2): iPhone 15 Pro, iPhone 15 Pro Max, all iPhone 16 models and later, iPhone Air, and iPhone Duo.

Facts:

- iOS 27 supports exactly the same iPhones as iOS 26 (iPhone 11 and later). [Apple: iPhone models compatible with iOS 27](https://support.apple.com/guide/iphone/iphone-models-compatible-with-ios-27-iphe3fa5df43/ios)
- There is no `UIRequiredDeviceCapabilities` value for Apple Intelligence. `iphone-performance-gaming-tier` (A17 Pro and later) is the closest proxy. Apple engineers recommend checking model availability at runtime instead, because Apple Intelligence also depends on region, language, user settings, and model download state. [Apple Developer Forums 797023](https://origin-devforums.apple.com/forums/thread/797023), [SystemLanguageModel](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel)
- A required capability cannot be added in a later App Store update without excluding devices of existing users, so the capability choice must be made before the first App Store release.

## Decision

- **Deployment target iOS 27.0.** It loses no Apple Intelligence device and enables Foundation Models image input and the iOS 27 SwiftData and SwiftUI improvements.
- **Runtime gate.** Features that need Apple Intelligence check `SystemLanguageModel.default.availability` and fall back gracefully (barcode, label, and manual paths work without it). Implemented with the recognition services in Phases 1–2.
- **LiDAR enhancement.** Pro models with scene depth get depth-assisted portions and the "Works best on this iPhone" note (Phase 2).
- **TestFlight:** no required capability.

## Pending decision (before the first App Store submission, Phase 5)

Whether to add `iphone-performance-gaming-tier` to `UIRequiredDeviceCapabilities` so unsupported iPhones never see the app in the store. If added, also set `GCSupportsGameMode = NO`. PRD DEV-2 is satisfied either by this key or by the runtime gate with a clear explanation screen.

## Consequences

- Testers on iOS 26 must update to iOS 27.
- Every Apple Intelligence feature needs a designed fallback state.
