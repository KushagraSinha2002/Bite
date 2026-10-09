"""Build the base Bite character and save Source/bite_master.blend.

Run headless:
    blender -b -P Scripts/build_bite.py

Blender is Z-up; the character faces -Y (toward the camera). The USD exporter
converts to Y-up.
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT = os.path.join(ROOT, "Source", "bite_master.blend")

BODY_TOP = "#FFA25C"
BODY_BOTTOM = "#F06A1C"
BLUSH = "#FF6A55"
IRIS = "#6E1C06"
PUPIL = "#2B0904"
CATCHLIGHT = "#FFFFFF"
MOUTH = "#B8322A"
TONGUE = "#F06A5E"

EYE_POSITIONS = {"Eye_L": (-0.36, 0.14), "Eye_R": (0.40, 0.12)}
MOUTH_POSITION = (0.03, -0.12)
CHEEK_POSITIONS = [(-0.56, -0.06), (0.62, -0.08)]

# Bite notch: directions (degrees, measured in the front XZ plane from +X)
# where tooth arcs are centred on the silhouette, with their radii.
BITE_ARCS = [(72.0, 0.22), (50.0, 0.25), (28.0, 0.21)]


def hex_to_linear(value, alpha=1.0):
    value = value.lstrip("#")
    channels = [int(value[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]

    def to_linear(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (*[to_linear(c) for c in channels], alpha)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_input(node, name, value):
    if name in node.inputs:
        node.inputs[name].default_value = value


def make_material(name, color, roughness=0.4, coat=0.0, subsurface=0.0, emission=0.0, vertex_color=None):
    material = bpy.data.materials.new(name)
    tree = material.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    set_input(bsdf, "Base Color", hex_to_linear(color))
    set_input(bsdf, "Roughness", roughness)
    set_input(bsdf, "Coat Weight", coat)
    set_input(bsdf, "Coat Roughness", 0.08)
    set_input(bsdf, "Subsurface Weight", subsurface)
    set_input(bsdf, "Subsurface Radius", (1.0, 0.45, 0.25))
    set_input(bsdf, "Subsurface Scale", 0.15)
    if emission > 0:
        set_input(bsdf, "Emission Color", hex_to_linear(color))
        set_input(bsdf, "Emission Strength", emission)
    if vertex_color:
        attribute = tree.nodes.new("ShaderNodeVertexColor")
        attribute.layer_name = vertex_color
        tree.links.new(attribute.outputs["Color"], bsdf.inputs["Base Color"])
    material.diffuse_color = hex_to_linear(color)
    return material


def object_from_bmesh(name, bm, material, vertex_group=None):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    if vertex_group:
        group = obj.vertex_groups.new(name=vertex_group)
        group.add(range(len(mesh.vertices)), 1.0, "REPLACE")
    return obj


def shape_body_vertex(co):
    x, y, z = co
    z *= 1.08
    y *= 0.8
    bottomness = (1.0 - z / 1.08) * 0.5
    width = 0.9 + 0.24 * bottomness
    x *= width
    y *= width
    x -= 0.08 * max(z, 0.0)
    if z < -0.8:
        z = -0.8 + (z + 0.8) * 0.22
    return Vector((x, y, z))


def build_body():
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=6, radius=1.0)
    for vertex in bm.verts:
        vertex.co = shape_body_vertex(vertex.co)

    bm.verts.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    origin = Vector((0.0, 0.0, 0.1))
    arcs = []
    for angle, radius in BITE_ARCS:
        direction = Vector((math.cos(math.radians(angle)), 0.0, math.sin(math.radians(angle))))
        hit, _, _, _ = tree.ray_cast(origin, direction)
        centre = hit + direction * 0.05
        arcs.append((centre.x, centre.z, radius))

    # Carve each arc through the full depth by sliding vertices toward the
    # body centre until they sit on the arc's inner boundary.
    ox, oz = origin.x, origin.z
    for _ in range(3):
        for vertex in bm.verts:
            x, y, z = vertex.co
            for cx, cz, radius in arcs:
                if math.hypot(x - cx, z - cz) >= radius:
                    continue
                length = math.hypot(x - ox, z - oz)
                ux, uz = (x - ox) / length, (z - oz) / length
                px, pz = cx - ox, cz - oz
                along = ux * px + uz * pz
                discriminant = along * along - (px * px + pz * pz) + radius * radius
                if discriminant < 0:
                    continue
                inner = along - math.sqrt(discriminant)
                if inner > 0:
                    x, z = ox + ux * inner, oz + uz * inner
            vertex.co = Vector((x, y, z))

    near_bite = [
        v for v in bm.verts
        if any(math.hypot(v.co.x - cx, v.co.z - cz) < r * 1.3 for cx, cz, r in arcs)
    ]
    for _ in range(3):
        bmesh.ops.smooth_vert(bm, verts=near_bite, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)

    material = make_material("M_Bite_Body", BODY_TOP, roughness=0.32, coat=0.6, subsurface=0.15, vertex_color="Col")
    body = object_from_bmesh("Bite_Body", bm, material)
    paint_body(body)
    return body


def paint_body(body):
    mesh = body.data
    attribute = mesh.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="POINT")
    top, bottom, blush = hex_to_linear(BODY_TOP), hex_to_linear(BODY_BOTTOM), hex_to_linear(BLUSH)
    zs = [v.co.z for v in mesh.vertices]
    z_min, z_max = min(zs), max(zs)
    for index, vertex in enumerate(mesh.vertices):
        t = (vertex.co.z - z_min) / (z_max - z_min)
        color = [bottom[i] + (top[i] - bottom[i]) * t for i in range(3)]
        if vertex.co.y < 0:
            for cx, cz in CHEEK_POSITIONS:
                d2 = (vertex.co.x - cx) ** 2 + ((vertex.co.z - cz) * 1.6) ** 2
                weight = 0.55 * math.exp(-d2 / (2 * 0.11**2))
                color = [color[i] + (blush[i] - color[i]) * weight for i in range(3)]
        attribute.data[index].color = (*color, 1.0)


def surface_frame(tree, x, z):
    hit, normal, _, _ = tree.ray_cast(Vector((x, -5.0, z)), Vector((0.0, 1.0, 0.0)))
    yaw = math.atan2(normal.x, -normal.y)
    return Matrix.Translation(hit) @ Matrix.Rotation(yaw, 4, "Z")


def ellipsoid(radius, scale, offset, segments=32, rings=16):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius)
    bmesh.ops.transform(bm, matrix=Matrix.Diagonal((*scale, 1.0)), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(offset), verts=bm.verts)
    return bm


def place(bm, frame):
    bmesh.ops.transform(bm, matrix=frame, verts=bm.verts)
    return bm


def build_eye(tree, group, materials):
    x, z = EYE_POSITIONS[group]
    frame = surface_frame(tree, x, z)
    parts = [
        (ellipsoid(0.19, (1.0, 0.4, 1.06), (0.0, 0.0, 0.0)), materials["iris"]),
        (ellipsoid(0.12, (1.0, 0.4, 1.06), (0.0, -0.034, 0.0)), materials["pupil"]),
        (ellipsoid(0.048, (1.0, 0.4, 1.0), (0.06, -0.068, 0.07), 16, 8), materials["catchlight"]),
        (ellipsoid(0.022, (1.0, 0.4, 1.0), (-0.06, -0.066, -0.065), 12, 6), materials["catchlight"]),
    ]
    return [object_from_bmesh(f"Bite_{group}_{i}", place(bm, frame), mat, group) for i, (bm, mat) in enumerate(parts)]


def build_mouth(tree, materials):
    frame = surface_frame(tree, *MOUTH_POSITION)
    bm = ellipsoid(0.1, (1.0, 0.35, 0.8), (0.0, 0.0, 0.0))
    bmesh.ops.bisect_plane(
        bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_outer=True
    )
    boundary = [e for e in bm.edges if e.is_boundary]
    bmesh.ops.holes_fill(bm, edges=boundary)
    mouth = object_from_bmesh("Bite_Mouth", place(bm, frame), materials["mouth"], "Mouth")
    tongue_bm = ellipsoid(0.055, (1.0, 0.3, 0.5), (0.0, -0.016, -0.05), 16, 8)
    tongue = object_from_bmesh("Bite_Tongue", place(tongue_bm, frame), materials["tongue"], "Mouth")
    return [mouth, tongue]


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = name
    joined.data.name = name
    return joined


def add_shape_keys(obj, eye_centres):
    mesh = obj.data
    coords = [v.co.copy() for v in mesh.vertices]
    z_min = min(c.z for c in coords)
    height = max(c.z for c in coords) - z_min
    groups = {g.index: g.name for g in obj.vertex_groups}
    vertex_group = [
        next((groups[g.group] for g in v.groups if groups[g.group].startswith("Eye")), None)
        for v in mesh.vertices
    ]

    def squash(c, i, amount):
        return Vector((c.x * (1 + 0.6 * amount), c.y * (1 + 0.6 * amount), z_min + (c.z - z_min) * (1 - amount)))

    def lean(c, i, direction):
        h = (c.z - z_min) / height
        return Vector((c.x + direction * 0.22 * h * h, c.y, c.z - 0.03 * h * h))

    def poke(c, i):
        if c.y > 0.15:
            return c.copy()
        w = math.exp(-((c.x - 0.02) ** 2 + (c.z + 0.05) ** 2) / (2 * 0.3**2))
        return Vector((c.x, c.y + 0.16 * w, c.z))

    def breathe(c, i):
        return Vector((c.x * 1.025, c.y * 1.025, z_min + (c.z - z_min) * 1.015))

    def blink(c, i):
        group = vertex_group[i]
        if not group:
            return c.copy()
        cz = eye_centres[group]
        return Vector((c.x, c.y, cz + (c.z - cz) * 0.08))

    keys = {
        "Squash": lambda c, i: squash(c, i, 0.18),
        "Stretch": lambda c, i: squash(c, i, -0.14),
        "LeanLeft": lambda c, i: lean(c, i, -1),
        "LeanRight": lambda c, i: lean(c, i, 1),
        "Poke": poke,
        "Breathe": breathe,
        "Blink": blink,
    }

    obj.shape_key_add(name="Basis", from_mix=False)
    for name, transform in keys.items():
        key = obj.shape_key_add(name=name, from_mix=False)
        key.value = 0.0
        for index, co in enumerate(coords):
            key.data[index].co = transform(co, index)


def look_at(obj, target):
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def build_stage():
    scene = bpy.context.scene

    camera_data = bpy.data.cameras.new("Camera")
    camera_data.lens = 85
    camera = bpy.data.objects.new("Camera", camera_data)
    scene.collection.objects.link(camera)
    camera.location = (0.0, -7.2, 0.12)
    look_at(camera, (0.0, 0.0, 0.12))
    scene.camera = camera

    for name, location, energy, size in [
        ("Key", (-3.0, -4.0, 4.0), 520, 5.0),
        ("Fill", (4.0, -3.5, 0.5), 250, 5.0),
        ("Rim", (2.5, 4.0, 3.0), 700, 3.0),
    ]:
        light_data = bpy.data.lights.new(name, type="AREA")
        light_data.energy = energy
        light_data.size = size
        light = bpy.data.objects.new(name, light_data)
        scene.collection.objects.link(light)
        light.location = location
        look_at(light, (0.0, 0.0, 0.0))

    world = bpy.data.worlds.new("World")
    scene.world = world
    background = world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = hex_to_linear("#FFF8F0")
    background.inputs["Strength"].default_value = 0.45

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 96
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.resolution_x = 900
    scene.render.resolution_y = 900
    scene.view_settings.view_transform = "Standard"


def main():
    reset_scene()
    materials = {
        "iris": make_material("M_Bite_Iris", IRIS, roughness=0.08, coat=1.0, emission=0.15),
        "pupil": make_material("M_Bite_Pupil", PUPIL, roughness=0.05, coat=1.0),
        "catchlight": make_material("M_Bite_Catchlight", CATCHLIGHT, roughness=0.1, emission=4.0),
        "mouth": make_material("M_Bite_Mouth", MOUTH, roughness=0.5),
        "tongue": make_material("M_Bite_Tongue", TONGUE, roughness=0.5),
    }

    body = build_body()
    body_mesh = bmesh.new()
    body_mesh.from_mesh(body.data)
    tree = BVHTree.FromBMesh(body_mesh)

    eye_centres = {}
    parts = [body]
    for group in EYE_POSITIONS:
        parts += build_eye(tree, group, materials)
        eye_centres[group] = surface_frame(tree, *EYE_POSITIONS[group]).translation.z
    parts += build_mouth(tree, materials)
    body_mesh.free()

    bite = join(parts, "Bite")
    add_shape_keys(bite, eye_centres)
    build_stage()

    triangles = sum(len(p.vertices) - 2 for p in bite.data.polygons)
    print(f"[Bite] vertices={len(bite.data.vertices)} triangles={triangles}")

    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUTPUT)
    print(f"[Bite] saved {OUTPUT}")


if __name__ == "__main__":
    main()
