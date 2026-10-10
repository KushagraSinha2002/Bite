# ADR-001: On-device AI first

- Status: Accepted, amended by [ADR-009](ADR-009-recognition-stack.md) (Foundation Models vision and Core AI instead of a converted Core ML model; Private Cloud Compute as an opt-in fallback)
- Date: 2026-10-09

## Context

Bite needs to recognize food from photos, text, and voice. The MVP has no backend, ships to TestFlight only, and is local-first. Apple provides Core ML, Vision, VisionKit, Speech, and Foundation Models, but no food recognizer.

## Options considered

1. **Cloud multimodal model via a Bite backend.** Best recognition quality today, but needs servers, keys, quotas, billing, privacy disclosures. Ongoing cost per scan.
2. **User-linked AI accounts.** Not viable: Anthropic and Google don't allow consumer-plan reuse; OpenAI's path requires approval.
3. **On-device pipeline:** custom Core ML food model + Vision segmentation + VisionKit barcode/label + Speech + Foundation Models for text understanding, with deterministic nutrition lookup.

## Decision

Option 3 for the MVP. All analysis runs on the device, except barcode lookups to a public food database.

- Food recognition: an open food-recognition model, fine-tuned on Indian, Continental, salad, and coffee data, converted to Core ML. Chosen in the Phase 2 spike.
- Text and voice: Foundation Models parses descriptions into structured items. It never produces nutrition numbers.
- Nutrition values: deterministic lookup from labels and databases.
- Everything behind `MealAnalyzing`, so a cloud implementation can be added later.

## Consequences

- No per-scan cost, works offline, strong privacy story.
- Recognition quality depends on our model and data work; this is the biggest MVP risk.
- App size grows with the model; needs a budget.

## Revisit when

- The Phase 2 benchmark shows on-device accuracy is unacceptable for the launch cuisines.
- Accounts and a backend arrive post-MVP, making cloud fallback practical.
