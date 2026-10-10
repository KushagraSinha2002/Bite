#!/usr/bin/env python3
"""Builds BiteServices/Resources/FoodCatalog.json from scripts/catalog/foods.json.

Every value comes from USDA FoodData Central (public domain): either one FDC record, or a
recipe of FDC ingredients in grams plus water, divided by the cooked yield. Downloads the
SR Legacy and FNDDS CSVs into build/fdc on first run.

Spec entries: id, name, group, aliases, servings ([label, amount]), and either "fdc" or
"recipe" ([fdc id, grams], optional "water" and cooked "yield" in grams). Optional: "unit"
("ml", values then per 100 ml using "density"), "isCounted", "note" (appended to source).

Usage: scripts/catalog/build_catalog.py [--verbose]
"""

import csv
import json
import os
import sys
import urllib.request
import zipfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SPEC = os.path.join(ROOT, "scripts", "catalog", "foods.json")
OUTPUT = os.path.join(ROOT, "BiteKit", "Sources", "BiteServices", "Resources", "FoodCatalog.json")
CACHE = os.path.join(ROOT, "build", "fdc")
DATASETS = {
    "SR Legacy": "FoodData_Central_sr_legacy_food_csv_2018-04",
    "FNDDS 2021-2023": "FoodData_Central_survey_food_csv_2024-10-31",
}
# SR Legacy uses nutrient ids; FNDDS uses the older nutrient numbers.
NUTRIENTS = {
    "1008": "calories", "208": "calories",
    "1003": "protein", "203": "protein",
    "1005": "carbohydrates", "205": "carbohydrates",
    "1004": "fat", "204": "fat",
}
FIELDS = ("calories", "protein", "carbohydrates", "fat")


def dataset_dir(name):
    folder = os.path.join(CACHE, name)
    if os.path.isdir(folder):
        return folder
    for child in os.listdir(CACHE) if os.path.isdir(CACHE) else []:
        candidate = os.path.join(CACHE, child, name)
        if os.path.isdir(candidate):
            return candidate
    os.makedirs(CACHE, exist_ok=True)
    archive = os.path.join(CACHE, name + ".zip")
    url = f"https://fdc.nal.usda.gov/fdc-datasets/{name}.zip"
    print(f"Downloading {url}", file=sys.stderr)
    urllib.request.urlretrieve(url, archive)
    with zipfile.ZipFile(archive) as z:
        z.extractall(CACHE)
    return dataset_dir(name)


def load_fdc():
    foods = {}
    for label, name in DATASETS.items():
        folder = dataset_dir(name)
        with open(os.path.join(folder, "food.csv"), newline="") as f:
            for row in csv.DictReader(f):
                foods[int(row["fdc_id"])] = {"description": row["description"], "dataset": label, "values": {}}
        with open(os.path.join(folder, "food_nutrient.csv"), newline="") as f:
            for row in csv.DictReader(f):
                field = NUTRIENTS.get(row["nutrient_id"])
                food = foods.get(int(row["fdc_id"]))
                if field and food is not None:
                    food["values"][field] = float(row["amount"])
    return foods


def per100g(entry, fdc):
    """Values per 100 g and a source string."""
    def record(fdc_id):
        food = fdc.get(fdc_id)
        if food is None:
            sys.exit(f"{entry['id']}: FDC {fdc_id} not found")
        missing = [f for f in FIELDS if f not in food["values"]]
        if missing:
            sys.exit(f"{entry['id']}: FDC {fdc_id} has no {', '.join(missing)}")
        return food

    if "fdc" in entry:
        food = record(entry["fdc"])
        return dict(food["values"]), f"USDA FDC {food['dataset']} {entry['fdc']}", [food["description"]]

    totals = dict.fromkeys(FIELDS, 0.0)
    weight = 0.0
    parts, descriptions = [], []
    for fdc_id, grams in entry["recipe"]:
        food = record(fdc_id)
        for field in FIELDS:
            totals[field] += food["values"][field] * grams / 100
        weight += grams
        parts.append(f"{fdc_id} {grams:g} g")
        descriptions.append(f"{grams:g} g {food['description']}")
    if water := entry.get("water", 0):
        weight += water
        parts.append(f"water {water:g} g")
    cooked = entry.get("yield", weight)
    if cooked != weight:
        parts.append(f"yield {cooked:g} g")
    return {f: v * 100 / cooked for f, v in totals.items()}, "Recipe from USDA FDC: " + ", ".join(parts), descriptions


def build(entry, fdc):
    values, source, descriptions = per100g(entry, fdc)
    if note := entry.get("note"):
        source += f" ({note})"
    unit = "milliliter" if entry.get("unit") == "ml" else "gram"
    density = entry.get("density", 1.0)
    factor = density if unit == "milliliter" else 1
    food = {
        "id": entry["id"],
        "name": entry["name"],
        "aliases": sorted({a.lower() for a in entry.get("aliases", [])}),
        "group": entry["group"],
        "per100Unit": unit,
        "per100": {f: round(values[f] * factor, 1) for f in FIELDS},
        "servings": [{"label": label, "amount": amount} for label, amount in entry["servings"]],
        "isCounted": entry.get("isCounted", False),
        "density": density,
        "source": source,
    }
    return food, descriptions


def main():
    verbose = "--verbose" in sys.argv
    spec = json.load(open(SPEC))
    fdc = load_fdc()
    foods, seen = [], {}
    for entry in spec:
        food, descriptions = build(entry, fdc)
        for key in [food["id"], food["name"].lower(), *food["aliases"]]:
            if key in seen and seen[key] != food["id"]:
                sys.exit(f"'{key}' is used by both {seen[key]} and {food['id']}")
            seen[key] = food["id"]
        foods.append(food)
        if verbose:
            n = food["per100"]
            print(f"{food['id']:28} {n['calories']:6.0f} kcal  P {n['protein']:5.1f}  C {n['carbohydrates']:5.1f}  F {n['fat']:5.1f}")
            for d in descriptions:
                print(f"{'':30}{d}")
    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
    with open(OUTPUT, "w") as f:
        f.write("[\n")
        f.write(",\n".join(json.dumps(food, sort_keys=True, ensure_ascii=False) for food in foods))
        f.write("\n]\n")
    print(f"Wrote {len(foods)} foods to {os.path.relpath(OUTPUT, ROOT)}")


if __name__ == "__main__":
    main()
