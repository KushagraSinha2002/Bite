# Phase 2 benchmark report

The Phase 2 exit gate ([ROADMAP](../product/ROADMAP.md)): how well Bite names foods and estimates calories from a photo on the weighed-meal benchmark ([protocol](phase-2-benchmark-protocol.md)), how fast, and whether its confidence means something.

- **Status:** not yet measured. The 40-meal pilot and the full set of 150 or more meals are still being collected.
- **Pipeline:** the variant chosen in [ADR-009](../decisions/ADR-009-recognition-stack.md) from the pilot.
- **Device:** iPhone 15 Pro Max (A17 Pro, the oldest supported chip), iOS 27, Debug build.

## Exit gate

| Gate | Target | Result |
|---|---|---|
| Benchmark size | 150 or more weighed meals, about 40 per cuisine group | – |
| Latency | p90 under 3 s on the iPhone 15 Pro Max | – |
| Calibration | low-confidence foods wrong measurably more often than high-confidence ones (one-sided p < 0.05) | – |

## How to fill this in

1. Collect the full set ([protocol](phase-2-benchmark-protocol.md)) and copy `Benchmark/manifest.json` into the repository.
2. Run the shipped variant, top angle, with `scripts/evaluate.sh` on the Mac (or from the Debug benchmark screen), and again from the Debug benchmark screen on the iPhone 15 Pro Max for latency.
3. Fit calibration on the Mac run and save it ([Fitting confidence calibration](phase-2-benchmark-protocol.md#fitting-confidence-calibration)):

   ```bash
   scripts/fit_calibration.py path/to/results/<variant>-top-<time> --recognizer onDeviceModel --write
   ```

4. Check the gate. This prints the sections below and exits with an error if any part fails:

   ```bash
   scripts/check_exit_gate.py path/to/results/<variant>-top-<time> --recognizer onDeviceModel \
       --latency path/to/device/results/<variant>-top-<time>
   ```

5. Paste the output below, update the gate table and status, and fill in the pilot results in ADR-009.

## Accuracy by cuisine group

Identity recall is the share of weighed foods Bite named; precision is the share of named foods that were on the plate. Calorie error is `|predicted − weighed| / weighed` for the whole meal.

| Group | Meals | Identity recall | Identity precision | Calorie error (mean) | Calorie error (median) |
|---|---|---|---|---|---|
| Indian | – | – | – | – | – |
| Continental | – | – | – | – | – |
| Salad | – | – | – | – | – |
| Coffee | – | – | – | – | – |
| All | – | – | – | – | – |

## Latency

Time from the downsampled photo to a draft, on the iPhone 15 Pro Max.

| p50 | p90 | Meals |
|---|---|---|
| – | – | – |

## Calibration

From `scripts/fit_calibration.py`: the reliability table before and after calibration, with expected calibration error (ECE) and Brier score.

### Before calibration

| Confidence | Foods | Mean confidence | Correct |
|---|---|---|---|
| – | – | – | – |

### After calibration

| Confidence | Foods | Mean confidence | Correct |
|---|---|---|---|
| – | – | – | – |

### Low against high confidence

From `scripts/check_exit_gate.py`, with Bite's levels: low is under 0.5, high is 0.8 or more.

| Confidence | Foods | Wrong |
|---|---|---|
| Low | – | – |
| High | – | – |

## Notes

Hard cases (dim light, covered bowls, shared plates), foods the catalog doesn't have, and anything that changed between the pilot and the full run.
