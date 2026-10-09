"""Export the Bite character from Source/bite_master.blend to Exports/*.usdz.

Run headless:
    blender -b Source/bite_master.blend -P Scripts/export_usdz.py -- v001
"""

import os
import sys

import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERSION = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "v001"
OUTPUT = os.path.join(ROOT, "Exports", f"bite_base_{VERSION}.usdz")

DESIRED_OPTIONS = {
    "selected_objects_only": True,
    "export_animation": False,
    "export_shapekeys": True,
    "export_materials": True,
    "generate_preview_surface": True,
    "export_mesh_colors": True,
    "export_normals": True,
    "export_uvmaps": True,
    "convert_orientation": True,
    "export_global_forward_selection": "NEGATIVE_Z",
    "export_global_up_selection": "Y",
    "root_prim_path": "/Bite",
}


def supported_options():
    available = bpy.ops.wm.usd_export.get_rna_type().properties.keys()
    skipped = sorted(set(DESIRED_OPTIONS) - set(available))
    if skipped:
        print(f"[Bite] exporter does not support: {', '.join(skipped)}")
    return {k: v for k, v in DESIRED_OPTIONS.items() if k in available}


def main():
    bite = bpy.data.objects["Bite"]
    bpy.ops.object.select_all(action="DESELECT")
    bite.select_set(True)
    bpy.context.view_layer.objects.active = bite

    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
    bpy.ops.wm.usd_export(filepath=OUTPUT, **supported_options())

    size_kb = os.path.getsize(OUTPUT) / 1024
    triangles = sum(len(p.vertices) - 2 for p in bite.data.polygons)
    print(f"[Bite] exported {OUTPUT} ({size_kb:.0f} KB, {triangles} triangles)")


if __name__ == "__main__":
    main()
