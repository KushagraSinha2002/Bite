#!/usr/bin/env python3
"""Checks the Phase 2 exit gate (docs/product/ROADMAP.md) on a full benchmark run.

Usage:
    scripts/check_exit_gate.py RESULTS_FOLDER --recognizer onDeviceModel [--latency DEVICE_RESULTS_FOLDER]

RESULTS_FOLDER is a run of the variant the app ships, top angle
(`Benchmark/results/<variant>-<angle>-<time>/`). Latency comes from the same run unless
--latency names a run from the Debug benchmark screen on the iPhone 15 Pro Max; simulator
latency doesn't count.

The gate:
  1. 150 or more meals, with identification accuracy and calorie error by cuisine group.
  2. p90 latency under 3 seconds.
  3. Calibrated low-confidence foods are wrong measurably more often than high-confidence
     ones: a one-sided two-proportion z-test at p < 0.05, with at least 10 foods in each.

Prints Markdown sections for docs/testing/phase-2-benchmark.md and exits 1 if any part fails.
Confidence is calibrated with the --recognizer curve in ConfidenceCalibration.json, as the app does.
"""

import argparse
import json
import math
import sys
from pathlib import Path

from fit_calibration import RECOGNIZERS, RESOURCE, load_points, probability

MINIMUM_MEALS = 150
MAXIMUM_P90_SECONDS = 3.0
MINIMUM_FOODS_PER_LEVEL = 10
SIGNIFICANCE = 0.05
LOW_BELOW, HIGH_FROM = 0.5, 0.8  # Confidence.mediumThreshold and highThreshold
GROUPS = ["indian", "continental", "salad", "coffee"]


def load_rows(folder):
    return json.loads((Path(folder) / "rows.json").read_text())


def mean(values):
    return sum(values) / len(values) if values else None


def percentile(p, values):
    """Nearest rank, as BenchmarkStatistics does."""
    if not values:
        return None
    ordered = sorted(values)
    rank = math.ceil(p / 100 * len(ordered))
    return ordered[min(max(rank, 1), len(ordered)) - 1]


def percent(value):
    return "–" if value is None else f"{value:.0%}"


def accuracy_table(rows):
    print("### Accuracy by cuisine group\n")
    print("| Group | Meals | Identity recall | Identity precision | Calorie error (mean) | Calorie error (median) |")
    print("|---|---|---|---|---|---|")
    for name in GROUPS + ["all"]:
        group = rows if name == "all" else [row for row in rows if row["cuisine"] == name]
        errors = [row["score"]["calorieError"] for row in group if row["score"].get("calorieError") is not None]
        print(
            f"| {name.capitalize()} | {len(group)} | {percent(mean([r['score']['identityRecall'] for r in group]))} "
            f"| {percent(mean([r['score']['identityPrecision'] for r in group]))} | {percent(mean(errors))} "
            f"| {percent(percentile(50, errors))} |"
        )
    print()


def calibrated(points, recognizer):
    curve = json.loads(RESOURCE.read_text())["identity"].get(recognizer)
    if not curve:
        return points
    return [(probability(curve["a"], curve["b"], score), label) for score, label in points]


def z_test(low, high):
    """One-sided p-value that the low-confidence error rate is above the high-confidence one."""
    low_errors = sum(1 - label for _, label in low)
    high_errors = sum(1 - label for _, label in high)
    pooled = (low_errors + high_errors) / (len(low) + len(high))
    spread = math.sqrt(pooled * (1 - pooled) * (1 / len(low) + 1 / len(high)))
    if spread == 0:
        return 1.0
    z = (low_errors / len(low) - high_errors / len(high)) / spread
    return 0.5 * math.erfc(z / math.sqrt(2))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder")
    parser.add_argument("--recognizer", required=True, choices=sorted(RECOGNIZERS))
    parser.add_argument("--latency", help="a run on the iPhone 15 Pro Max, if RESULTS_FOLDER isn't one")
    arguments = parser.parse_args()

    rows = load_rows(arguments.folder)
    accuracy_table(rows)
    meals_pass = len(rows) >= MINIMUM_MEALS

    latencies = [row["score"]["latency"] for row in load_rows(arguments.latency or arguments.folder)]
    p50, p90 = percentile(50, latencies), percentile(90, latencies)
    latency_pass = p90 is not None and p90 < MAXIMUM_P90_SECONDS
    print("### Latency\n")
    print(f"p50 {p50:.2f} s, p90 {p90:.2f} s over {len(latencies)} meals\n" if latencies else "No meals.\n")

    points = calibrated(load_points([arguments.folder]), arguments.recognizer)
    low = [point for point in points if point[0] < LOW_BELOW]
    high = [point for point in points if point[0] >= HIGH_FROM]
    print("### Calibration\n")
    print("| Confidence | Foods | Wrong |")
    print("|---|---|---|")
    for name, level in [("Low", low), ("High", high)]:
        print(f"| {name} | {len(level)} | {percent(mean([1 - label for _, label in level]))} |")
    enough = len(low) >= MINIMUM_FOODS_PER_LEVEL and len(high) >= MINIMUM_FOODS_PER_LEVEL
    p_value = z_test(low, high) if enough else None
    calibration_pass = p_value is not None and p_value < SIGNIFICANCE
    print(f"\nOne-sided p = {p_value:.4f}\n" if p_value is not None else "\nToo few foods in a level to test.\n")

    print("### Exit gate\n")
    for passed, text in [
        (meals_pass, f"{len(rows)} meals (need {MINIMUM_MEALS})"),
        (latency_pass, f"p90 latency under {MAXIMUM_P90_SECONDS:.0f} s"),
        (calibration_pass, "low-confidence foods are wrong measurably more often"),
    ]:
        print(f"- [{'x' if passed else ' '}] {text}")
    if not (meals_pass and latency_pass and calibration_pass):
        sys.exit(1)


if __name__ == "__main__":
    main()
