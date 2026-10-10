# Phase 2 weighed-meal benchmark: protocol

The benchmark measures how well Bite names foods and estimates calories from a photo (PRD REC-9). Every meal is photographed, then each component is weighed, so the reference values come from real weights and the [food catalog](../decisions/ADR-010-nutrition-source.md), not from guesses.

| Stage | Meals | Per group (Indian, Continental, Salads, Coffee) | Used for |
|---|---|---|---|
| Pilot | 40 | about 10 | choosing the recognition pipeline ([ADR-009](../decisions/ADR-009-recognition-stack.md)) |
| Full | 150 or more | about 40 | the Phase 2 exit gate and confidence calibration |

## You need

- A Debug build of Bite installed from Xcode on the iPhone 15 Pro Max (LiDAR, and the A17 Pro is the oldest supported chip).
- A kitchen scale with 1 g resolution and a tare button.

## For each meal

1. **Open the kit:** Home, then the scale icon at the top left, then **New weighed meal**.
2. **Photograph before eating.** Plate the meal as you normally would.
   - **Top:** hold the phone straight above the plate, 30 to 40 cm away, the plate filling most of the frame.
   - **45°:** the angle you'd normally use for a food photo.
   - Use normal room light. Don't move bowls closer together or tidy the plate; the benchmark should look like real use.
3. **Weigh each component.** Tare the scale with an empty bowl or plate, then weigh each component separately. If it's already plated, weigh the full plate, remove one component, weigh again, and note the difference.
   - Pieces (rotis, idlis, eggs): enter the total grams and the number of pieces.
   - Drinks: weigh the cup full, then empty, and enter the difference in grams.
   - Sauces, chutneys and dressings count as their own items when you can separate them.
4. **Name each item** as you'd say it ("Dal tadka", "Jeera rice", "Cappuccino with oat milk"). The evaluation matches names to the food catalog; unmatched names are listed for review.
5. **Choose the cuisine group** and add notes for anything unusual: dim light, a covered bowl, a shared plate, leftovers.
6. **Save.** Leftovers: if you didn't finish, weigh what's left and subtract it.

## Variety to aim for

- **Indian:** dal, sabzi, rice, roti or paratha, curd, dosa or idli with chutney and sambar, biryani, poha, chole, paneer dishes, mixed thalis.
- **Continental:** pasta, sandwiches, pizza slices, omelettes, grilled chicken or fish with sides, soups.
- **Salads:** leafy, grain bowls, fruit bowls, with and without dressing.
- **Coffee:** espresso, cappuccino, latte, filter coffee, cold coffee; plant milks; with and without sugar.

Include a few hard cases on purpose: dim light, overlapping items, deep bowls, and a dessert next to a main dish.

## Getting the data to the Mac

The meals are in the Files app under **On My iPhone, Bite, Benchmark**: one folder per meal (`meal.json`, `top.heic`, `angled.heic`) plus `manifest.json`. AirDrop the `Benchmark` folder to the Mac, for example to `~/BiteBenchmark`.

- Photos stay out of git: they are personal and large.
- `Benchmark/manifest.json` in the repository is the committed record of every meal's items and weights (copy it from the folder).

## Running the evaluation

```bash
BITE_BENCHMARK_DIR=~/BiteBenchmark BITE_VARIANT=stub scripts/evaluate.sh
```

This runs the `BiteEvaluations` test target (Apple's Evaluations framework) on a simulator. It is not part of `Bite.xctestplan`, so CI never needs the photos.

- `BITE_VARIANT` picks the recognizer (`RecognitionVariant` in BiteServices). `stub` is Phase 1's behaviour and scores zero, as a floor; `v1-fm-vision` is the on-device Foundation Model. The simulator can run only these two.
- `BITE_ANGLE` is `top` (default) or `angled`.
- Each run writes `results/<variant>-<angle>-<time>/` in the benchmark folder: `report.md`, `rows.json` (every meal's prediction and score, used to fit confidence calibration) and an `.xcevalresult` that Xcode opens.

The report shows identity recall and precision, calorie error (mean and median), portion error over correctly named foods, latency p50 and p90 per cuisine group, and a confidence calibration table. Food matching uses the catalog: an item's `foodID`, or else its name or alias. Simulator latency is not the exit-gate number; that is measured on the iPhone 15 Pro Max. Results go in [phase-2-benchmark.md](phase-2-benchmark.md).

## Running on the device

The Debug benchmark screen's **Run a recognizer** runs any variant over the meals on the phone and saves the same `report.md` and `rows.json` under `Benchmark/results`. Use it for:

- **Latency for the exit gate**, on the iPhone 15 Pro Max.
- **`v2-fm-clip` and `v3-clip`**, which need Core AI; the simulator SDK doesn't have it. Export the model first with `scripts/models/export_clip.py` (needs `uv`), then copy `build/models/clip/` into **Bite, Benchmark, models** in the Files app.
- **`pcc`**, the Private Cloud Compute upper bound, once the app has the Private Cloud Compute entitlement. Without it Foundation Models stops the process, so the variant is hidden until then.

## Fitting confidence calibration

Benchmark runs record raw recognizer scores. Fit the curves on a run of the variant the app ships, top angle, once the full set is in:

```bash
scripts/fit_calibration.py path/to/results/v1-fm-vision-top-<time> --recognizer onDeviceModel
```

For V2, pass `--recognizer onDeviceModel --recognizer clip`. The script prints the reliability table before and after, with expected calibration error and Brier score; paste both into [phase-2-benchmark.md](phase-2-benchmark.md). Add `--write` to save the curve and bump the version in `BiteKit/Sources/BiteServices/Resources/ConfidenceCalibration.json`, which the app loads. Fitting needs at least 50 foods, and refuses a curve where higher scores aren't more often right.

## Checking the exit gate

```bash
scripts/check_exit_gate.py path/to/results/v1-fm-vision-top-<time> --recognizer onDeviceModel \
    --latency path/to/device/results/v1-fm-vision-top-<time>
```

It checks the three parts of the Phase 2 gate: at least 150 meals, p90 latency under 3 s (from the `--latency` run on the iPhone 15 Pro Max), and calibrated low-confidence foods wrong measurably more often than high-confidence ones. It prints the tables for [phase-2-benchmark.md](phase-2-benchmark.md) and exits with an error if a part fails.
