#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["torch", "transformers", "coreai-torch"]
# ///
"""Exports CLIP ViT-B/32 (MIT licence) for CLIPFoodClassifier (ADR-009 V2 and V3).

Writes into build/models/clip (not committed):
- clip-image.aimodel: the image encoder, pixel_values [1, 3, 224, 224] -> image_embeds [1, 512].
- clip-food.json: the manifest CLIPFoodClassifier.Manifest reads, with one unit-length text
  embedding per catalog food, averaged over "a photo of <name>, a type of food." for the name
  and its first aliases.

Copy the folder's contents to Documents/Benchmark/models on the device (Files app) to run the
Core AI variants from the Debug benchmark screen.

Based on apple/coreai-models models/clip/export.py, which exports the whole model.
Usage: scripts/models/export_clip.py [--dtype float16|float32] (needs uv: brew install uv)
"""

import argparse
import json
import os
import shutil

import torch
from coreai_torch import TorchConverter, get_decomp_table
from transformers import CLIPModel, CLIPTokenizer

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CATALOG = os.path.join(ROOT, "BiteKit", "Sources", "BiteServices", "Resources", "FoodCatalog.json")
OUTPUT = os.path.join(ROOT, "build", "models", "clip")
MODEL = "openai/clip-vit-base-patch32"
IMAGE_SIZE = 224
MEAN = [0.48145466, 0.4578275, 0.40821073]
STD = [0.26862954, 0.26130258, 0.27577711]
ALIASES_PER_FOOD = 3


class ImageEncoder(torch.nn.Module):
    """Float32 in and out, whatever the weights' precision, as CLIPFoodClassifier sends float32."""

    def __init__(self, clip, dtype):
        super().__init__()
        self.clip = clip.to(dtype)
        self.dtype = dtype

    def forward(self, pixel_values):
        pooled = self.clip.vision_model(pixel_values=pixel_values.to(self.dtype)).pooler_output
        embeds = self.clip.visual_projection(pooled).float()
        return embeds / embeds.norm(dim=-1, keepdim=True)


def text_embeddings(clip, tokenizer):
    with open(CATALOG) as file:
        foods = json.load(file)
    embeddings = {}
    with torch.no_grad():
        for food in foods:
            names = [food["name"]] + food["aliases"][:ALIASES_PER_FOOD]
            prompts = [f"a photo of {name}, a type of food." for name in names]
            tokens = tokenizer(prompts, padding=True, return_tensors="pt")
            embeds = clip.get_text_features(**tokens)
            embeds = embeds / embeds.norm(dim=-1, keepdim=True)
            mean = embeds.mean(dim=0)
            embeddings[food["id"]] = (mean / mean.norm()).tolist()
    return embeddings


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dtype", choices=["float16", "float32"], default="float16")
    args = parser.parse_args()
    dtype = {"float16": torch.float16, "float32": torch.float32}[args.dtype]

    clip = CLIPModel.from_pretrained(MODEL).eval()
    tokenizer = CLIPTokenizer.from_pretrained(MODEL)
    embeddings = text_embeddings(clip, tokenizer)

    logit_scale = clip.logit_scale.exp().item()
    encoder = ImageEncoder(clip, dtype).eval()
    example = torch.randn(1, 3, IMAGE_SIZE, IMAGE_SIZE)
    with torch.no_grad():
        exported = torch.export.export(encoder, args=(example,)).run_decompositions(get_decomp_table())
    program = (
        TorchConverter()
        .add_exported_program(exported, input_names=["pixel_values"], output_names=["image_embeds"])
        .to_coreai()
    )
    program.optimize()

    shutil.rmtree(OUTPUT, ignore_errors=True)
    os.makedirs(OUTPUT)
    program.save_asset(os.path.join(OUTPUT, "clip-image.aimodel"))
    manifest = {
        "model": "clip-image.aimodel",
        "function": "main",
        "input": "pixel_values",
        "output": "image_embeds",
        "imageSize": IMAGE_SIZE,
        "mean": MEAN,
        "std": STD,
        "logitScale": logit_scale,
        "embeddings": embeddings,
    }
    with open(os.path.join(OUTPUT, "clip-food.json"), "w") as file:
        json.dump(manifest, file)
    print(f"Wrote {OUTPUT} ({len(embeddings)} foods)")


if __name__ == "__main__":
    main()
