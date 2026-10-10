# ADR-010: Nutrition composition source

- Status: Accepted
- Date: 2026-10-10

## Context

ADR-001 and [ADR-009](ADR-009-recognition-stack.md) keep nutrition numbers out of models: recognizers name foods and portions, and values come from a deterministic lookup. Bite needs per-100 g energy and macros, densities and natural servings ("1 katori") for about 150 dishes across Indian, Continental, salads and coffee, under a licence that allows shipping the values inside an app that may later be paid.

## Options considered

1. **Indian Food Composition Tables 2017 (ICMR-NIN).** The reference for Indian ingredients, but its terms require written permission for electronic products.
2. **Indian Nutrient Databank (INDB).** Per-recipe values for over 1,000 Indian dishes, built on IFCT. Its GitHub repository has no licence, so it's all rights reserved until the authors agree.
3. **USDA FoodData Central (FDC).** Public domain (CC0). SR Legacy and FNDDS cover Continental foods, salads and coffee well and include some Indian dishes; most Indian dishes are missing.
4. **Open Food Facts.** ODbL; packaged products by barcode, not home-cooked dishes. Already used for barcodes ([ADR-007](ADR-007-barcode-database.md)).
5. **Commercial APIs (Nutritionix, Edamam, FatSecret).** Per-call cost, a network dependency and terms that limit caching.

## Decision

- **The food catalog is built from USDA FoodData Central.** `scripts/catalog/build_catalog.py` turns `scripts/catalog/foods.json` into `BiteServices/Resources/FoodCatalog.json`. Each dish is either one FDC record or a recipe of FDC ingredients in grams, plus water and a cooked yield, so Indian dishes such as dal, sabzi and poha are computed from public-domain ingredients. Every entry cites its FDC ids.
- **INDB and IFCT replace the recipe-derived Indian values only after permission.** Requests are tracked in [Licence requests](../research/LICENCE_REQUESTS.md). A grant must cover redistribution inside an app.
- **Open Food Facts stays the source for packaged foods.**
- **Servings and aliases are ours:** natural servings (katori, roti, cup) and Hinglish aliases are written by hand in `foods.json` and checked by `FoodCatalogTests`.
- Values in drafts carry `.estimate` provenance; the user can correct them (PRD CON-7).

## Consequences

- No licence risk and no network dependency: the catalog ships in the app and works offline.
- Recipe-derived Indian values depend on our recipes. Proxy ingredients (queso fresco for paneer, for example) are noted on the entry and should be the first replaced if INDB or IFCT permission arrives.
- Adding a dish means editing `foods.json` and rerunning the script; the tests catch implausible values, missing citations and duplicate aliases.
- The benchmark's reference nutrition uses the same catalog, so calorie error measures recognition and portions, not database disagreement.

## Revisit when

- INDB or ICMR-NIN grants permission.
- The benchmark shows calorie error dominated by catalog values for a cuisine group.
- Bite needs micronutrients, which FDC has but the catalog doesn't carry yet.
