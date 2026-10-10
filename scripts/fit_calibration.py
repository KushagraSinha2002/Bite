#!/usr/bin/env python3
"""Fits confidence calibration (Platt scaling) from benchmark runs and updates the app's curves.

Usage:
    scripts/fit_calibration.py RESULTS_FOLDER [RESULTS_FOLDER ...] --recognizer onDeviceModel [--recognizer clip]
        [--write]

Each RESULTS_FOLDER is a benchmark run (`Benchmark/results/<variant>-<angle>-<time>/`) whose
`rows.json` holds raw scores: benchmark runs never apply calibration. Fit on the variant the app
ships (ADR-009). The fitted curve is stored for every --recognizer that variant uses; for V2 that
is onDeviceModel and clip.

Prints the reliability table before and after, with expected calibration error (ECE) and Brier
score, for docs/testing/phase-2-benchmark.md. --write bumps the version and saves the curve to
BiteKit/Sources/BiteServices/Resources/ConfidenceCalibration.json.
"""

import argparse
import json
import math
import sys
from pathlib import Path

RESOURCE = (
    Path(__file__).resolve().parent.parent
    / "BiteKit/Sources/BiteServices/Resources/ConfidenceCalibration.json"
)
RECOGNIZERS = {"onDeviceModel", "privateCloudCompute", "clip"}
MINIMUM_POINTS = 50


def load_points(folders):
    points = []
    for folder in folders:
        rows = json.loads((Path(folder) / "rows.json").read_text())
        for row in rows:
            for point in row["score"]["calibrationPoints"]:
                points.append((point["confidence"], 1 if point["isCorrect"] else 0))
    return points


def probability(a, b, score):
    z = a * score + b
    if z >= 0:
        return math.exp(-z) / (1 + math.exp(-z))
    return 1 / (1 + math.exp(z))


def fit_platt(points):
    """Platt (1999) with Lin, Lin and Weng's (2007) Newton iteration and smoothed targets."""
    positives = sum(label for _, label in points)
    negatives = len(points) - positives
    high = (positives + 1) / (positives + 2)
    low = 1 / (negatives + 2)
    targets = [high if label else low for _, label in points]
    a, b = 0.0, math.log((negatives + 1) / (positives + 1))
    for _ in range(100):
        h11 = h22 = 1e-12
        h21 = g1 = g2 = 0.0
        for (score, _), target in zip(points, targets):
            p = probability(a, b, score)
            d2 = p * (1 - p)
            h11 += score * score * d2
            h22 += d2
            h21 += score * d2
            d1 = target - p
            g1 += score * d1
            g2 += d1
        if abs(g1) < 1e-9 and abs(g2) < 1e-9:
            break
        determinant = h11 * h22 - h21 * h21
        da = -(h22 * g1 - h21 * g2) / determinant
        db = -(-h21 * g1 + h11 * g2) / determinant
        a, b = a + da, b + db
    return a, b


def reliability(points):
    """Rows of (range, count, mean confidence, accuracy) by tenths, plus ECE and Brier score."""
    buckets = [[] for _ in range(10)]
    for confidence, label in points:
        buckets[min(int(confidence * 10), 9)].append((confidence, label))
    rows = []
    ece = 0.0
    for index, bucket in enumerate(buckets):
        if not bucket:
            continue
        mean = sum(c for c, _ in bucket) / len(bucket)
        accuracy = sum(label for _, label in bucket) / len(bucket)
        ece += len(bucket) / len(points) * abs(mean - accuracy)
        rows.append((f"{index / 10:.1f}–{(index + 1) / 10:.1f}", len(bucket), mean, accuracy))
    brier = sum((c - label) ** 2 for c, label in points) / len(points)
    return rows, ece, brier


def print_table(title, points):
    rows, ece, brier = reliability(points)
    print(f"### {title}\n")
    print("| Confidence | Foods | Mean confidence | Correct |")
    print("|---|---|---|---|")
    for bucket, count, mean, accuracy in rows:
        print(f"| {bucket} | {count} | {mean:.0%} | {accuracy:.0%} |")
    print(f"\nECE {ece:.3f}, Brier {brier:.3f}, {len(points)} foods\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folders", nargs="+")
    parser.add_argument("--recognizer", action="append", required=True, choices=sorted(RECOGNIZERS))
    parser.add_argument("--write", action="store_true")
    arguments = parser.parse_args()

    points = load_points(arguments.folders)
    if len(points) < MINIMUM_POINTS:
        sys.exit(f"Only {len(points)} foods with a confidence; fit on at least {MINIMUM_POINTS}.")
    a, b = fit_platt(points)
    if a >= 0:
        sys.exit(f"The fit has slope {a:.3f}: higher scores aren't more often right, so it isn't usable.")
    calibrated = [(probability(a, b, score), label) for score, label in points]

    print_table("Before calibration", points)
    print_table("After calibration", calibrated)
    print(f"Curve: a = {a:.4f}, b = {b:.4f}")

    if arguments.write:
        resource = json.loads(RESOURCE.read_text())
        resource["version"] += 1
        resource["fittedOn"] = ", ".join(Path(folder).name for folder in arguments.folders)
        for recognizer in arguments.recognizer:
            resource["identity"][recognizer] = {"a": round(a, 4), "b": round(b, 4)}
        RESOURCE.write_text(json.dumps(resource, indent=2, sort_keys=True, ensure_ascii=False) + "\n")
        print(f"Wrote version {resource['version']} to {RESOURCE}")


if __name__ == "__main__":
    main()
