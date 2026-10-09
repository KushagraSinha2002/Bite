# Bite: Initial Findings

| | |
|---|---|
| Status | Research snapshot |
| Research date | 2026-10-09 |
| Related | [Sources](SOURCES.md), [Product Direction](../product/PRODUCT_DIRECTION.md), [MVP PRD](../product/MVP_PRD.md) |

This document records the evidence behind Bite's direction. It is a snapshot. Prices, APIs, and policies change, so re-check them before implementation and again before App Store submission.

**Evidence labels**

- **Verified:** official documentation, peer-reviewed research, or current official pricing.
- **Directional:** app reviews, Reddit, Medium, and similar. Useful for patterns, but self-selected.
- **Hypothesis:** our inference. Needs validation with testers or data.

## 1. Market landscape

The market splits into four groups.

| Group | Examples | Strength | Weakness |
|---|---|---|---|
| Database-first | MyFitnessPal, Lose It!, MyNetDiary, Cronometer | Coverage, barcode reliability | Manual effort, ads, paywall creep |
| Adaptive coaching | MacroFactor | Dynamic targets, non-judgmental tone | No free tier; needs consistent input |
| Photo-first AI | Cal AI, Foodvisor, BiteSnap, SnapCalorie | Very fast logging | Portion and hidden-ingredient errors |
| Lifestyle | Yazio, Lifesum | Recipes, fasting, attractive design | Opaque scores, correction friction |

**Central tension (Directional):** convenience wins the first week; confidence and accumulated personal data win the year.

## 2. What users praise (Directional)

- Logging a common meal in seconds (photo, barcode, saved meals, copy previous day).
- MyFitnessPal's database breadth.
- MacroFactor's trend smoothing, adaptive targets, and refusal to shame.
- Cronometer's verified data.
- Photo AI for restaurants, travel, and social meals, where precision is impossible anyway.

## 3. What users complain about (Directional)

**Accuracy and correction**

- Photos miss oil, butter, sauces, sugar, and fillings.
- Cooked vs dry weights confused; soft foods mis-sized.
- Repeat scans of the same plate give different answers.
- Mixed and regional dishes (Indian, Asian, homemade) perform worst.
- Corrections are slow or don't stick.

**UX and reliability**

- Scans that disappear before saving; failed syncs.
- Redesigns that add taps.
- Ads and features moving behind paywalls.

**Emotional design**

- Red/green scoring and streak pressure cause guilt for some users.

**Billing**

- Hidden pricing until the end of onboarding, short trials rolling into annual plans, hard cancellation.
- One user-run analysis of about 5,200 reviews found billing dominated negative reviews of AI-first apps. Methodology was not audited.

## 4. Market gaps Bite can own (Hypothesis)

1. **Confidence-aware estimates:** ranges and per-component confidence instead of one authoritative number.
2. **One useful follow-up question:** "Was this fried?" "Is that a full bowl?"
3. **Correction memory:** learn the user's usual portions, plates, cups, and coffee orders.
4. **Data provenance:** label value vs database vs AI estimate, visibly distinguished.
5. **Non-judgmental by design:** Mindful Mode, neutral language, no punitive mechanics.
6. **Apple-native polish:** most competitors feel cross-platform.

## 5. Photo AI accuracy limits (Verified)

- A 2024 *Nutrients* study found image recognition identifies foods reasonably well but automatic energy estimates remain inaccurate, especially for mixed and culturally diverse dishes.
- A 2025 evaluation of GPT-4-class models on 114 meal photos found about 93% precision naming foods, but about 27% mean absolute difference on nutrients, and weight underestimated in about 76% of photos.

**Implication:** Bite must treat any visual estimate as a starting point, show uncertainty, and make correction fast. Accuracy claims need our own benchmark against weighed meals.

## 6. Apple platform capabilities (Verified)

| Capability | Framework | What it does | What it does not do |
|---|---|---|---|
| Image model execution | Core ML, Vision | Runs custom models on the Neural Engine, offline | Ships no food recognizer |
| Segmentation | Vision (foreground instance masks) | Separates objects from background | Doesn't label food |
| Barcode and text | VisionKit `DataScannerViewController` | Live barcode and label OCR | Doesn't classify food or estimate portions |
| Depth | ARKit scene depth (LiDAR) | Meter-scale depth with confidence | Can't see hidden ingredients; reflective surfaces degrade it |
| Language | Foundation Models | On-device structured text generation (iOS 26+) | Image input is newer (iOS 27); must not invent nutrition values |
| Speech | Speech framework | On-device transcription where supported | — |
| Health | HealthKit | Read/write calories and macros per type | Read-permission denial is invisible to the app |

**HealthKit specifics (Verified)**

- Separate read and write permission per data type; request in context.
- Write only confirmed, accurate data.
- Apps cannot tell whether read access was denied; denied data just looks empty.
- Store stable metadata on each sample so Bite can update or delete its own entries without duplicates.

## 7. Cloud AI and account linking (Verified)

Relevant post-MVP, recorded now so the architecture doesn't assume the wrong thing.

| Provider | Can a user link their consumer subscription? |
|---|---|
| OpenAI | Partially. "Sign in with ChatGPT" lets eligible Plus/Pro users authorize apps to use their plan, but commercial apps need OpenAI approval. |
| Anthropic | No. Consumer Claude plans cannot power third-party apps. API keys only. |
| Google | No. Gemini OAuth authenticates identity but doesn't transfer a consumer subscription allowance; usage bills to a Cloud project. |

**Implication:** a dependable cloud mode needs a Bite-operated backend that holds provider keys, enforces quotas, and routes requests. Deferred until after the MVP.

## 8. 3D mascot feasibility (Verified + design judgment)

- **Pipeline:** Blender to USD/USDZ to Reality Composer Pro to RealityKit. Supported and Apple-recommended.
- **SceneKit** is soft-deprecated; don't start new work in it.
- **RealityKit** provides animation, gestures, collision, and rigid-body physics, but **not** runtime soft-body simulation.
- **Water-balloon feel** is achievable with shape keys (blend shapes) driven by touch and spring math. A custom Metal soft-body solver is unnecessary for the MVP.
- **Rive** is a strong alternative for frequent 2D reactions; decision recorded in [ADR-002](../decisions/ADR-002-mascot-rendering.md).
- Initial budgets (judgment, to be measured): 15k-35k triangles, 1K textures, one main light, no always-on particles.

## 9. Mascot precedents (Verified + design judgment)

- **Duolingo:** streak animation improvements raised 7-day retention for new learners by 1.7%. Celebration works, but guilt-based persistence is risky in food contexts.
- **Finch:** unconditional companionship. Don't copy "feed the pet by logging"; it could encourage compulsive logging.
- **Headspace:** rounded characters explain abstract ideas while staying adult.

**Bite's blend:** Finch's companionship, Headspace's explanation, Duolingo's celebration, without punishment.

## 10. Color research (Verified + design judgment)

- Color-taste and color-mood associations are real but culturally variable and inconsistent across studies. Palette choices should support tone and hierarchy, not claim to change appetite.
- Red/green food scoring reinforces food morality and fails for color-vision deficiencies.
- The chosen palette is documented in [Product Direction](../product/PRODUCT_DIRECTION.md#9-visual-direction).

## 11. Open risks

| Risk | Impact | Current stance |
|---|---|---|
| **No Apple food recognizer** | Highest technical unknown | Phase 2 spike: fine-tune an open food model on Indian, Continental, salad, and coffee data; convert to Core ML. Fall back to Foundation Models image input where available, plus text/voice. |
| **Barcode lookup needs network** | "No backend" ≠ "no network" | Call a public database (for example Open Food Facts) directly from the device. Label OCR stays offline. |
| **Weak Indian packaged-food coverage** | Barcode misses | Label scanning is the primary fallback; allow manual entry. |
| **Portion estimation without LiDAR** | Lower accuracy on non-Pro devices | Natural portions ("about one medium bowl"), presets, remembered plates, optional second angle. |
| **Nutrition database licensing** | Legal and coverage | Prefer public-domain sources (USDA FoodData Central, Indian Food Composition Tables where licensing allows). Review before TestFlight. |
| **Mascot performance** | Battery, thermals, app size | Measure on the oldest supported device; enforce budgets. |
| **Cuisine breadth** | Accuracy expectations | Accept any cuisine; benchmark only the launch set; show uncertainty honestly. |

## 12. Questions still open

- Which open food-recognition model gives the best accuracy per megabyte on Indian dishes?
- Is Foundation Models image input reliable enough to be a primary path on iOS 27 devices?
- Which nutrition database gives acceptable Indian dish coverage under a usable license?
- Does a 3D RealityKit mascot measurably feel more premium than a Rive mascot to testers?
