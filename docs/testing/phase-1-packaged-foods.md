# Phase 1: packaged-food checklist

The exit gate asks that barcode and label capture give correct values for 20 packaged
products, at least 10 of them Indian, **both in the fixture tests and on a real device**.
The fixture half runs in CI; the device half is filled in by hand on an iPhone running the
Phase 1 build.

## How to check on a device

1. Install the Phase 1 TestFlight build (or run from Xcode on your iPhone).
2. **Barcode:** Home → Barcode, point at the barcode. Note what the confirmation sheet
   shows: name, the default portion and calories. Compare with the expected column (allow
   ±2% for rounding). Mark ✅, ⚠️ (close, note why) or ❌.
3. **Label:** Home → Photo, then the Label mode (or "Scan the Label" when a barcode isn't found).
   Lay the pack flat in good light. Compare per-100 values the same way.
4. **Offline:** turn on Airplane Mode and scan one product you scanned before: it should
   come back from history with the same values. Scan one you have not: you should see
   "You're offline, and I haven't seen this product before" with Scan the Label and Enter Values.
5. Record the device and iOS version at the top of the results.

Expected values come from the recorded Open Food Facts responses in
`BiteKit/Tests/BiteServicesTests/Fixtures/OpenFoodFacts` and are asserted by
`OpenFoodFactsMappingTests`. Values are per 100 g (or 100 ml for drinks): calories,
protein (P), carbohydrates (C) and fat (F) in grams.

**Device:** ____________  **iOS:** ______  **Build:** ______  **Date:** ______

## Barcode (Open Food Facts)

| # | Barcode | Product | Expected per 100 | Serving | Fixture | Device barcode | Device label |
|---|---|---|---|---|---|---|---|
| 1 | `8901719134845` | Parle-G Biscuit | 448 kcal · P 7 · C 78.4 · F 11.8 | 15 g | ✅ | | |
| 2 | `8901719134852` | Parle G biscuit (implausible in the database: Bite shows the "check against the pack" warning) | 3.4 kcal · P 6.9 · C 77.3 · F 13 | — | ✅ | | |
| 3 | `8901063139329` | Britannia Bourbon | 492 kcal · P 4.7 · C 73.4 · F 19.9 | 10 g | ✅ | | |
| 4 | `8906010500764` | Balaji wafers chataka pataka | 514 kcal · P 7 · C 63.3 · F 25 | 30 g | ✅ | | |
| 5 | `8901063093522` | Britannia Good Day - Cashew Cookies | 512 kcal · P 7 · C 67 · F 24 | 15 g | ✅ | | |
| 6 | `8901058017687` | Maggi | 384 kcal · P 8.2 · C 59.4 · F 12.5 | 70 g | ✅ | | |
| 7 | `8901063162914` | Britannia Marie Gold Biscuit | 445 kcal · P 7.9 · C 79.5 · F 10.6 | 15 g | ✅ | | |
| 8 | `8901764042911` | Thums up | 39 kcal · P 0 · C 9.7 · F 0 | 200 ml | ✅ | | |
| 9 | `8901491100519` | Kurkure | 557 kcal · P 6 · C 57.7 · F 33.7 | 20 g | ✅ | | |
| 10 | `8901262010016` | Amul Pasteurized Butter | 714.3 kcal · P 0 · C 0 · F 78.6 | 100 g | ✅ | | |
| 11 | `8901262200196` | Amul Masti Spiced Buttermilk 200ml | 28.5 kcal · P 1.5 · C 1.8 · F 1.5 | 200 ml | ✅ | | |
| 12 | `8901030897542` | Kissan fresh tomato | 133 kcal · P 1.1 · C 31 · F 0.4 | 15 g | ✅ | | |
| 13 | `8901719135248` | Parle Krackjack | 489 kcal · P 6.8 · C 70.5 · F 19.9 | 100 g | ✅ | | |
| 14 | `8906010500023` | Balaji POTATO WAFERS (implausible in the database: Bite shows the "check against the pack" warning) | 132.41 kcal · P 7.7 · C 53.4 · F 32.9 | — | ✅ | | |
| 15 | `8901595862962` | Ching's Secret Schezwan Chutney | 108.51 kcal · P 0 · C 20 · F 2 | 20 g | ✅ | | |
| 16 | `3017620425035` | Nutella | 539 kcal · P 6.3 · C 57.5 · F 30.9 | 33 g | ✅ | | |
| 17 | `5449000000996` | Coca-Cola Original | 42.4 kcal · P 0 · C 10.6 · F 0 | 330 ml | ✅ | | |
| 18 | `7622202225512` | Cadbury Original Oreo | 483 kcal · P 5.2 · C 71.9 · F 19.6 | 16.7 g | ✅ | | |
| 19 | `5000108478119` | Quaker White Oats | 374 kcal · P 11 · C 60 · F 8 | 40 g | ✅ | | |
| 20 | `90162602` | Red Bull Energy Drink | 46.37 kcal · P 0 · C 11 · F 0 | 250 ml | ✅ | | |
| 21 | `7613035833272` | Nestlé Perrier (no values in the database: Bite offers Scan the Label) | — | — | ✅ | | |
| 22 | `8900000000005` | Unknown product (not in the database) | Not found: Scan the Label or Enter Values | — | ✅ | | |

## Label (on-device reading)

Rendered label images live in `BiteKit/Tests/BiteServicesTests/Fixtures/Labels`
(made by `scripts/render-label-fixtures.swift` from `labels.json`) and are read by the real
Vision reader in `LabelFixtureTests`. On a device, photograph real packs; the expected
values are what's printed on the pack.

| # | Fixture | Expected per 100 | Fixture | Device |
|---|---|---|---|---|
| 1 | `01-glucose-biscuit-fssai` | 454 kcal · P 6.9 · C 77 · F 13 | ✅ | |
| 2 | `02-cream-biscuit-bilingual` | 492 kcal · P 4.7 · C 73.4 · F 19.9 | ✅ | |
| 3 | `03-namkeen-kj-kcal` | 514 kcal · P 7 · C 63.3 · F 25 | ✅ | |
| 4 | `04-noodles-decimal-commas` | 384 kcal · P 8.2 · C 59.4 · F 12.5 | ✅ | |
| 5 | `05-us-nutrition-facts` | Per serving (55 g): 230 kcal · P 3 · C 37 · F 8 | ✅ | |
| 6 | `06-cola-per-100-ml` | 39 kcal · P 0 · C 9.7 · F 0 | ✅ | |
| 7 | `07-cookies-energy-two-rows` | 512 kcal · P 7 · C 67 · F 24 | ✅ | |
| 8 | `08-candy-missing-protein` | 390 kcal · P 0 · C 97.5 · F 0 | ✅ | |
| 9 | `09-oats-serving-column-first` | 374 kcal · P 11 · C 60 · F 8 | ✅ | |
| 10 | `10-chips-per-gram-header` | 557 kcal · P 6 · C 57.7 · F 33.7 | ✅ | |
| 11 | `11-snack-kj-only` | 556.9 kcal · P 6 · C 57.7 · F 33.7 | ✅ | |
| 12 | `12-curd-per-100-g` | 63 kcal · P 3.1 · C 4.4 · F 3.6 | ✅ | |
| 13 | `13-chocolate-serving-size-row` | 534 kcal · P 7.6 · C 58.5 · F 29.8 | ✅ | |
| 14 | `14-biscuit-kj-kcal-pair` | 448 kcal · P 7 · C 78.4 · F 11.8 | ✅ | |
| 15 | `15-buttermilk-bilingual-ml` | 28.5 kcal · P 1.5 · C 1.8 · F 1.5 | ✅ | |
| 16 | `16-marie-rotated` | 445 kcal · P 7.9 · C 79.5 · F 10.6 | ✅ | |
| 17 | `17-ketchup-low-contrast` | 133 kcal · P 1.1 · C 31 · F 0.4 | ✅ | |
| 18 | `18-butter` | 722 kcal · P 0.5 · C 0 · F 80 | ✅ | |
| 19 | `19-ready-meal-per-serve-rda` | Per serving (300 g): 420 kcal · P 12.6 · C 54 · F 17.1 | ✅ | |
| 20 | `20-masala-noodles-full` | 384 kcal · P 8.2 · C 59.4 · F 12.5 | ✅ | |

## Live lookup (automated)

`scripts/scan-products.sh` runs every barcode above through the app against the live Open
Food Facts database, with the fake camera, and saves a screenshot of each result to
`build/scan-products/`. It checks the lookup and the confirmation sheet, not reading a
printed barcode, so the device columns above still need a real phone and real packs.

**Run:** 2026-10-10, iPhone 17 simulator, iOS 27.0, 0.2.0 (main at `06632fe`).
Values compared per default serving (per 100 × serving size), ±2%.

| # | Product | Shown | Result |
|---|---|---|---|
| 1 | Parle-G | 15 g: 67 kcal · P 1 · C 11.8 · F 1.8 | ✅ |
| 2 | Parle G (implausible) | 100 g: 3 kcal + "These numbers don't add up" | ✅ warning shown |
| 3 | Britannia Bourbon | 10 g: 49 kcal · P 0.5 · C 7.3 · F 2 | ✅ |
| 4 | Balaji chataka pataka | 30 g: 154 kcal · P 2.1 · C 19 · F 7.5 | ✅ |
| 5 | Good Day Cashew | 15 g: 77 kcal · P 1 · C 10.1 · F 3.6 | ✅ |
| 6 | Maggi | 70 g: 269 kcal · P 5.7 · C 41.6 · F 8.8 | ✅ |
| 7 | Marie Gold | 15 g: 67 kcal · P 1.2 · C 11.9 · F 1.6 | ✅ |
| 8 | Thums Up | 200 mL: 78 kcal · C 19.4 | ✅ |
| 9 | Kurkure | 20 g: 111 kcal · P 1.2 · C 11.5 · F 6.7 | ✅ |
| 10 | Amul Butter | 100 g: 714 kcal · F 78.6 | ✅ (database serving is 100 g) |
| 11 | Amul Masti Buttermilk | 200 mL: 57 kcal · P 3 · C 3.6 · F 3 | ✅ |
| 12 | Kissan Ketchup | 15 g: 20 kcal · P 0.2 · C 4.6 · F 0.1 | ✅ |
| 13 | Krackjack | 100 g: 489 kcal · P 6.8 · C 70.5 · F 19.9 | ✅ |
| 14 | Balaji Potato Wafers (implausible) | 100 g: 132 kcal + "These numbers don't add up" | ✅ warning shown |
| 15 | Ching's Schezwan Chutney | 1 tsp, 20 g: 22 kcal · P 0 · C 4 · F 0.4 | ✅ (was 35 kcal: the database gives 177 kcal and 454 kJ per 100 g; the serving now follows the per-100 g choice) |
| 16 | Nutella | 33 g: 178 kcal · P 2.1 · C 19 · F 10.2 | ✅ |
| 17 | Coca-Cola | 330 mL: 140 kcal · C 35 | ✅ |
| 18 | Oreo | 16.7 g: 81 kcal · P 0.9 · C 12 · F 3.3 | ✅ |
| 19 | Quaker Oats | 40 g: 150 kcal · P 4.4 · C 24 · F 3.2 | ✅ |
| 20 | Red Bull | 250 mL: 116 kcal · C 27.5 | ✅ |
| 21 | Perrier (no values) | "I know this product, but not its nutrition values" + Scan the Label, Enter Values | ✅ |
| 22 | Unknown barcode | "I don't know this product yet" + Scan the Label, Enter Values | ✅ |

**Live lookup:** 22 / 22 correct after the fixes in `test/live-barcode-scan` (first run: 21 / 22,
with #15's calories wrong, "1 serving (1 portion (70 g))" on #6, #17 and #19, and "ml" next to "mL").

## Hard labels (automated)

`HardLabelTests` turns four label fixtures into bad photos (upside down, tilted 20°, shot at
an angle, curved like a bottle, dim and noisy, blurred) and reads them with real Vision OCR.
A bad photo may be unreadable or miss fields, but a value it reads must be right or trip the
"These numbers don't add up" warning.

**Run:** 2026-10-10, iPhone 17 simulator, iOS 27.0.

| Label | Upside down | Tilted | Angled | Curved | Dim | Blurred |
|---|---|---|---|---|---|---|
| 01 Glucose biscuit (FSSAI) | ✅ | ⚠️ warned | ✅ | ✅ | ✅ | ✅ |
| 06 Cola per 100 mL | ◐ | ⚠️ warned | ◐ | ◐ | ◐ | ◐ |
| 15 Buttermilk (Hindi + English) | ✅ | ✅ | ◐ | ⚠️ warned | ✅ | ✅ |
| 20 Masala noodles (full panel) | ✅ | ✅ | ✅ (was ❌) | ✅ | ✅ | ✅ |

✅ read right · ◐ right, with fields left blank for the user (cola's lone "0"s are never read,
even straight) · ⚠️ some values wrong, with the warning shown · ❌ wrong values, no warning.

**Hard labels:** 24 / 24 safe, 0 silently wrong. The angled noodles photo used to log a 70 g
serving at 384 kcal (the per-100 g column): its header split over two lines. Fixed by
merging split header lines and checking the column order against the serving size.

## Scenarios (automated)

UI tests in `BiteUITests/CaptureFlowTests.swift`, with the fake camera and product database.
`-offline` makes the product database unreachable while history still works,
`-seed-scanned-product` puts a Parle-G scanned yesterday in history, and `-fake-transcript`
stands in for the microphone.

**Run:** 2026-10-10, iPhone 17 and iPhone SE (3rd generation) simulators, iOS 27.0. Each new
test passed 3 times in a row on iPhone SE, with retries off.

| Scenario | Test | Checks | Result |
|---|---|---|---|
| B3 Hard labels | `HardLabelTests` | 24 bad photos read right or warned (table above) | ✅ |
| B4 Not found | `testNotFoundBarcodeTakesTypedValues` | Enter Values, type name and values, save; Home shows "Local chikki, 250 kcal" | ✅ (was "Unknown meal": a blank meal name now takes the item names) |
| B5 Portions | `testPackPortionScalesWithServingsAndGrams` | 1 serving 67 kcal → 2 servings 134 → Grams 15 g 67 → 30 g 134 → row "30 g" | ✅ |
| B6 Save, edit, delete | `testEditingAPackPortionUpdatesTheSavedMeal`, `testCaptureConfirmSaveEditAndDelete` | Edit a saved pack to 2 servings shows 134 kcal; delete empties Home and the Diary | ✅ |
| B7 Repeat meal | `testRepeatMealConfirmsQuickly` | Repeat card to saved, 5 times, each under 15 s | ✅ |
| B8 Offline, known | `testOfflineKnownProductComesFromHistory` | Parle-G from history, 67 kcal, no failure screen | ✅ |
| B8 Offline, new | `testOfflineUnknownProductExplainsItself` | "You're offline, and I haven't seen this product before" + Scan the Label, Enter Values | ✅ |
| B9 Dictation | `testDictatedMealBecomesThreeItems` | Start, Stop; field holds the transcript; items Rotis (2 servings), Dal, Lassi (1 glass) | ✅ |

Still on a phone: real packs at an angle, in dim light and on a bottle (B3); real Airplane
Mode (B8); real speech and the vibration on Start and Stop (B9).

## Results

- Barcode on device: __ / 21 products correct (plus the unknown barcode behaves as expected)
- Label on device: __ / 20 correct
- Offline history: ☐ works  ☐ fails
- Notes:
