"""Render checkpoint PNGs from Source/bite_master.blend into Renders/.

Run headless:
    blender -b Source/bite_master.blend -P Scripts/render_checkpoint.py -- v001
"""

import math
import os
import sys

import bpy
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RENDERS = os.path.join(ROOT, "Renders")
VERSION = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "v001"


def render(path, size):
    scene = bpy.context.scene
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"[Bite] rendered {path}")


def contact_sheet(paths, columns, output):
    images = [bpy.data.images.load(p) for p in paths]
    width, height = images[0].size
    rows = math.ceil(len(images) / columns)
    sheet = np.ones((rows * height, columns * width, 4), dtype=np.float32)
    sheet[..., :3] = (1.0, 0.973, 0.941)
    for index, image in enumerate(images):
        pixels = np.array(image.pixels[:], dtype=np.float32).reshape(height, width, 4)
        alpha = pixels[..., 3:4]
        row = rows - 1 - index // columns
        column = index % columns
        tile = sheet[row * height : (row + 1) * height, column * width : (column + 1) * width]
        tile[..., :3] = pixels[..., :3] * alpha + tile[..., :3] * (1 - alpha)
    result = bpy.data.images.new("ContactSheet", columns * width, rows * height, alpha=True)
    result.pixels = sheet.ravel()
    result.filepath_raw = output
    result.file_format = "PNG"
    result.save()
    print(f"[Bite] contact sheet {output}")


def main():
    os.makedirs(RENDERS, exist_ok=True)
    bite = bpy.data.objects["Bite"]
    keys = bite.data.shape_keys.key_blocks

    render(os.path.join(RENDERS, f"{VERSION}_front.png"), 900)

    bite.rotation_euler.z = math.radians(-32)
    render(os.path.join(RENDERS, f"{VERSION}_three_quarter.png"), 900)
    bite.rotation_euler.z = math.radians(60)
    render(os.path.join(RENDERS, f"{VERSION}_side.png"), 600)
    bite.rotation_euler.z = 0

    key_paths = []
    for key in keys[1:]:
        key.value = 1.0
        path = os.path.join(RENDERS, "keys", f"{VERSION}_key_{key.name}.png")
        render(path, 420)
        key_paths.append(path)
        key.value = 0.0

    contact_sheet(key_paths, 4, os.path.join(RENDERS, f"{VERSION}_shape_keys.png"))


if __name__ == "__main__":
    main()
