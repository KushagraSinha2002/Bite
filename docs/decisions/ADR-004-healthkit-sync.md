# ADR-004: HealthKit sample ownership and sync

- Status: Accepted
- Date: 2026-10-09

## Context

Users can sync confirmed meals to Apple Health and later edit or delete them. HealthKit samples are immutable; edits require delete-and-replace. Duplicates would erode trust.

## Decision

- Sync is **off by default**; enabled globally in onboarding or Settings, with a per-meal toggle on the confirmation sheet.
- Permission is requested when the user enables sync.
- Write types: dietary energy, protein, carbohydrates, total fat. Beverages also write water where applicable.
- Write **immediately after Save** as a single `HKCorrelation` of type food containing the nutrient samples.
- Every sample carries metadata: `HKMetadataKeyFoodType` (meal name) and a custom `BiteMealID` key. `HKMetadataKeySyncIdentifier` = meal ID and `HKMetadataKeySyncVersion` = edit counter, so HealthKit replaces rather than duplicates.
- `HealthSyncRecord` stores sample UUIDs locally.
- **Edit:** write the new version with an incremented sync version (HealthKit replaces the previous one).
- **Delete:** delete Bite-owned samples by UUID, falling back to a metadata predicate.
- **Per-meal toggle turned off after sync:** delete that meal's samples.
- No scheduled or batch sync in the MVP.

## Consequences

- Deterministic, duplicate-free behavior that's easy to test with a fake health store.
- If the user revokes write permission, edits can't propagate; Bite shows a gentle notice and keeps local data.

## Revisit when

- Micronutrients are added post-MVP.
- Multi-device sync could cause two devices to write the same meal.
