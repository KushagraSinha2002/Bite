# ADR-009: Recognition stack on iOS 27

- Status: Accepted, amended by [ADR-011](ADR-011-cloud-recognition.md) for the MVP (Gemini first; the weighed pilot is optional after TestFlight). Amends [ADR-001](ADR-001-on-device-ai.md).
- Date: 2026-10-10

## Context

ADR-001 planned an open food-recognition model, fine-tuned and converted to Core ML. WWDC26 changed what's available on iOS 27:

- **Foundation Models reads images.** The on-device model takes `Attachment(image)` prompts and answers with guided generation (`GenerationSchema`), so it can pick names from a fixed list.
- **Core AI** (`import CoreAI`, `.aimodel`) replaces Core ML as the runtime for models an app ships. Models are exported from PyTorch with `coreai-torch`, specialized for the device and cached. Apple's `coreai-models` repository has export recipes for CLIP ViT-B/32 and other vision models.
- **Private Cloud Compute** (`PrivateCloudComputeLanguageModel`) runs a larger Apple model on Apple's servers with the same privacy guarantees as Apple Intelligence. It needs an entitlement, has daily per-user limits and is free for apps under 2M downloads.
- **The Evaluations framework** measures model features in Swift Testing.

Research also shaped the decision:

- Calories from RGB alone are about 26% off (Nutrition5k); adding depth brings that to about 16.5%.
- Multimodal models are weak at portion size.
- MobileCLIP weights are research-only, and Food-101 and Khana are non-commercial, so none of them can ship or train shipped weights. CLIP ViT-B/32 (MIT), EfficientSAM (Apache-2.0), YOLOS (Apache-2.0) and Qwen3-VL (Apache-2.0) can.

## Options considered

Each runs on the weighed-meal benchmark (`RecognitionVariant` in BiteServices, [protocol](../testing/phase-2-benchmark-protocol.md)):

1. **V1: Foundation Models vision.** The on-device model names each food from the catalog's dish names, counts pieces and names containers. It never gives numbers.
2. **V2: V1 plus Core AI CLIP.** CLIP compares each Vision foreground region with a text embedding per catalog food, raises or lowers the model's confidence by agreement, and adds a food the model missed when CLIP is sure.
3. **V3: Core AI CLIP alone.** For devices where Apple Intelligence is off. Typical servings only, since a classifier can't count.
4. **Qwen3-VL on Core AI.** Only if V1 and V2 miss accuracy; much larger to ship.
5. **Private Cloud Compute.** Measured as an upper bound, not as the default.
6. **Fine-tune and convert an open model (ADR-001's plan).** Needs licensed Indian food training data we don't have, and Core ML is no longer the runtime to target.

## Decision

- **Names come from Foundation Models vision (V1),** checked by **Core AI CLIP (V2)** when the CLIP model is installed. **V3** covers devices without Apple Intelligence. The pilot decides whether V2's gain over V1 is worth about 150 MB of CLIP; if it isn't, V1 ships alone and V3 is dropped.
- **Portions come from evidence, not the model:** LiDAR depth on Pro iPhones, piece counts, recognised containers (katori, glass, plate) and the catalog's typical servings, in that order. Grams are shown only at high portion confidence (REC-6).
- **Nutrition values come from the food catalog** ([ADR-010](ADR-010-nutrition-source.md)), never from a model. This part of ADR-001 is unchanged.
- **Confidence is calibrated** with Platt scaling fitted on the benchmark, per recognizer. Overall confidence is the calorie-weighted item confidence.
- **Private Cloud Compute is an opt-in fallback.** It's off by default; when the user turns it on in Settings, a low-confidence photo gets a second look while online. It returns names and counts only, values still come from the catalog, and the item is marked "Checked with Private Cloud Compute". This amends ADR-001's "all analysis runs on the device".
  - Only the downsampled photo is sent, and only when overall confidence is low. The setting is read for each photo, so turning it off applies at once.
  - When the daily limit is reached (`quotaUsage.isLimitReached` or a `quotaLimitReached` error), the device's estimate is kept and the sheet says why. Offline or other failures keep the device's estimate silently.
  - If the Private Cloud Compute model can't read images, the second look doesn't run. A text-only refinement is possible but not built, because the pilot must first show the image path helps.
  - To turn it on: add the Private Cloud Compute capability and entitlement, then set `AppDependencies.hasPrivateCloudCompute` to `true`. Until then Settings doesn't show the toggle.
- **Everything stays behind `MealAnalyzing`.** Phase 1's `MealDescriptionParser` and the barcode and label paths keep working without Apple Intelligence.
- **Core AI assets** are exported with `scripts/models/export_clip.py` (based on Apple's recipe), bundled if all models total under about 100 MB so REC-1 works offline from first launch, otherwise downloaded with Background Assets. Specialization never runs during capture.

## Consequences

- No training data or training pipeline to maintain; recognition improves with Apple's model updates, which the benchmark must re-check.
- Recognition needs Apple Intelligence for V1 and V2. ADR-006's runtime gate already handles devices where it's off.
- Core AI exists only in the device SDK, not the simulator, so CLIP code sits behind `#if canImport(CoreAI)` and V2 and V3 are measured from the Debug benchmark screen on a device.
- Private Cloud Compute brings a network path, a privacy disclosure and daily limits. Without the entitlement, Foundation Models stops the process instead of throwing, so the code must never touch `PrivateCloudComputeLanguageModel` in builds without it.
- Library photos have no depth, and only Pro iPhones have LiDAR; other photos get lower portion confidence, which is honest by design.

## Pilot results

To be filled in from `Benchmark/results` after the 40-meal pilot: identity recall and precision, calorie error and latency p50 and p90 per variant and cuisine group, measured on the iPhone 15 Pro Max.

## Revisit when

- The pilot shows V1 and V2 below the accuracy we need for a cuisine group (then try Qwen3-VL).
- Foundation Models vision latency on the A17 Pro misses the 3-second p90 gate.
- Apple ships a food-aware model or Private Cloud Compute limits change.
