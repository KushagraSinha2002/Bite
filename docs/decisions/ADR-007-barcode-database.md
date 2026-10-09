# ADR-007: Barcode product data from Open Food Facts

- Status: Accepted
- Date: 2026-10-09

## Context

CAP-5 requires that a scanned barcode is looked up in a public food database and that nutrition comes from the product record, never from AI. The launch market is India, so the database must cover Indian packaged foods, and Bite has no backend, so the app calls the database directly. The MVP has no budget for a paid nutrition API.

## Options considered

1. **Open Food Facts.** Free, open data (ODbL), strong and growing Indian coverage, no API key. Volunteer-entered, so values can be wrong or missing. Read limit of 15 product requests per minute per user; a custom User-Agent is required.
2. **USDA FoodData Central.** Free and accurate for US branded foods; almost no Indian products; needs an API key, which would ship inside the app.
3. **Commercial APIs (Nutritionix, Edamam, FatSecret).** Better curation; paid tiers, API keys in the app, and terms that restrict caching and display.

## Decision

Option 1, read only.

- **API:** v3 product endpoint (`/api/v3/product/<barcode>`), which replaces the deprecated v2, with a minimal `fields=` list so responses stay small.
- **Identity:** every request sends `User-Agent: Bite/<version> (<contact email>)`, as Open Food Facts requires.
- **Rate limits:** no automatic retries. A 429 or 503 response becomes a calm "Couldn't reach the food database" state. Results, including "not found", are cached in memory for 10 minutes.
- **Offline first:** before calling the network, Bite checks local history for the same barcode (`MealStoring.latestItem(withBarcode:)`), so products you've logged before work offline.
- **Accuracy:** values pass an Atwater plausibility check (4/4/9 kcal per gram of protein, carbohydrate and fat). Failing values are shown with "Check these against the pack" and are never blocked.
- **Attribution:** database values are credited "Open Food Facts" in the confirmation sheet, as the ODbL requires.
- **Never in the MVP:** writing or contributing product data back.
- **Fallback:** "Product not found" leads to the nutrition label scan, carrying the barcode over.

## Consequences

- No API key, no account and no cost.
- Values can be wrong. Plausibility checks, the label fallback and provenance badges keep the user in control.
- The network client lives in `BiteServices` behind the `ProductLookup` protocol, so the source can change without touching features.
- The User-Agent contact email is a release requirement; the owner fills in the Open Food Facts API usage form.

## Revisit when

- Indian coverage proves too thin in testing (the 20-product exit gate).
- Bite gains a backend that can proxy, cache or combine sources.
- Open Food Facts changes its terms or limits.
