"""
Blender 5.2 Low-Poly Curved Desert Arena Wall Kit Generator
Generates 3 clean, faceted low-poly .glb assets into assets/models/desert/v3_kit/:
  - arena_wall_curved.glb
  - arena_wall_broken_corner.glb
  - arena_wall_gate_pillar.glb

Conventions:
- Blender +Z = Godot +Y (up), Blender -Y = Godot +Z (outward), Blender +X = Godot +X.
- Ground pivot at (0, 0, 0), min_z = 0 -> Godot min_y = 0, total height = 4.20m (matches Gate_S02).
- 45-deg arc segments centered at R_mid = 6.30m (R_in = 5.80m, R_out = 6.80m), origin at segment midpoint.
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "..", ".."))
BRICKS_ALBEDO = os.path.join(REPO_ROOT, "assets", "textures", "desert", "bricks_084_albedo.png")

R_MID = 6.30
R_IN = 6.08
R_OUT = 6.52
WALL_H = 5.60
PLINTH_H = 0.38
CAP_BASE_H = 5.26
HALF_ARC_DEG = 22.8  # +0.3 deg overlap per end so adjacent 45-deg segments seal tightly


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_materials():
    # 0: Main masonry with Bricks 084 image texture
    mat_wall = bpy.data.materials.new(name="mat_desert_arena_wall")
    mat_wall.use_nodes = True
    nt = mat_wall.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Roughness"].default_value = 0.90
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.20
        if os.path.exists(BRICKS_ALBEDO):
            tex_node = nt.nodes.new("ShaderNodeTexImage")
            tex_node.image = bpy.data.images.load(BRICKS_ALBEDO, check_existing=True)
            nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = (0.82, 0.69, 0.48, 1.0)

    # 1: Sandstone dark trim (plinth & coping cap, matching desert_root_gate)
    mat_trim = bpy.data.materials.new(name="mat_sandstone_trim")
    mat_trim.use_nodes = True
    bsdf_t = mat_trim.node_tree.nodes.get("Principled BSDF")
    if bsdf_t:
        bsdf_t.inputs["Base Color"].default_value = (0.76, 0.59, 0.36, 1.0)
        bsdf_t.inputs["Roughness"].default_value = 0.88
        if "Specular IOR Level" in bsdf_t.inputs:
            bsdf_t.inputs["Specular IOR Level"].default_value = 0.22

    # 2: Sandstone cap highlight
    mat_cap = bpy.data.materials.new(name="mat_sandstone_cap")
    mat_cap.use_nodes = True
    bsdf_c = mat_cap.node_tree.nodes.get("Principled BSDF")
    if bsdf_c:
        bsdf_c.inputs["Base Color"].default_value = (0.84, 0.68, 0.44, 1.0)
        bsdf_c.inputs["Roughness"].default_value = 0.85
        if "Specular IOR Level" in bsdf_c.inputs:
            bsdf_c.inputs["Specular IOR Level"].default_value = 0.22

    return [mat_wall, mat_trim, mat_cap]


def arc_pt(theta_rad, r, z):
    """Map polar arc angle (0 = segment center) and radius r around center (0, R_MID, 0)."""
    x = r * math.sin(theta_rad)
    y = R_MID - r * math.cos(theta_rad)
    return (x, y, z)


def add_arc_wedge(bm, t0, t1, r_in_bot, r_out_bot, r_in_top, r_out_top, z0, z1, mat_idx=0, cap_left=True, cap_right=True):
    """Add a single radial prism segment between angles t0 < t1 and heights z0 < z1."""
    v00 = bm.verts.new(arc_pt(t0, r_in_bot, z0))
    v10 = bm.verts.new(arc_pt(t1, r_in_bot, z0))
    v11 = bm.verts.new(arc_pt(t1, r_out_bot, z0))
    v01 = bm.verts.new(arc_pt(t0, r_out_bot, z0))

    u00 = bm.verts.new(arc_pt(t0, r_in_top, z1))
    u10 = bm.verts.new(arc_pt(t1, r_in_top, z1))
    u11 = bm.verts.new(arc_pt(t1, r_out_top, z1))
    u01 = bm.verts.new(arc_pt(t0, r_out_top, z1))

    faces = [
        bm.faces.new([v01, v11, v10, v00]),  # Bottom
        bm.faces.new([u00, u10, u11, u01]),  # Top
        bm.faces.new([v00, v10, u10, u00]),  # Inner face (-Y / +Z inward)
        bm.faces.new([v11, v01, u01, u11]),  # Outer face (+Z outward)
    ]
    if cap_left:
        faces.append(bm.faces.new([v01, v00, u00, u01]))
    if cap_right:
        faces.append(bm.faces.new([v10, v11, u11, u10]))

    for f in faces:
        f.material_index = mat_idx
    return faces


def add_box(bm, center, size, mat_idx=0, top_scale=(1.0, 1.0)):
    cx, cy, cz = center
    sx, sy, sz = size
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    tx, ty = top_scale
    v0 = bm.verts.new((cx - hx, cy - hy, cz - hz))
    v1 = bm.verts.new((cx + hx, cy - hy, cz - hz))
    v2 = bm.verts.new((cx + hx, cy + hy, cz - hz))
    v3 = bm.verts.new((cx - hx, cy + hy, cz - hz))
    v4 = bm.verts.new((cx - hx * tx, cy - hy * ty, cz + hz))
    v5 = bm.verts.new((cx + hx * tx, cy - hy * ty, cz + hz))
    v6 = bm.verts.new((cx + hx * tx, cy + hy * ty, cz + hz))
    v7 = bm.verts.new((cx - hx * tx, cy + hy * ty, cz + hz))
    faces = [
        bm.faces.new([v3, v2, v1, v0]),
        bm.faces.new([v4, v5, v6, v7]),
        bm.faces.new([v0, v1, v5, v4]),
        bm.faces.new([v2, v3, v7, v6]),
        bm.faces.new([v3, v0, v4, v7]),
        bm.faces.new([v1, v2, v6, v5]),
    ]
    for f in faces:
        f.material_index = mat_idx
    return faces


def add_arc_band(bm, angles_deg, r_in_bot, r_out_bot, r_in_top, r_out_top, z0, z1, mat_idx=0):
    for i in range(len(angles_deg) - 1):
        t0 = math.radians(angles_deg[i])
        t1 = math.radians(angles_deg[i + 1])
        add_arc_wedge(
            bm, t0, t1,
            r_in_bot, r_out_bot, r_in_top, r_out_top,
            z0, z1,
            mat_idx=mat_idx,
            cap_left=(i == 0),
            cap_right=(i == len(angles_deg) - 2),
        )


def apply_box_uvs(bm, scale=0.28):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def finalize_and_export(name, bm, mats):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uvs(bm)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    for poly in obj.data.polygons:
        poly.use_smooth = False

    # Ensure ground pivot at min_z == 0
    min_z = min(v.co.z for v in obj.data.vertices)
    if abs(min_z) > 1e-4:
        for v in obj.data.vertices:
            v.co.z -= min_z
        obj.data.update()

    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    out_path = os.path.join(SCRIPT_DIR, f"{name}.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported {out_path} ({len(obj.data.polygons)} polys)")


def build_curved_arc(out_name, half_arc_deg, steps, rib_degs):
    clear_scene()
    mats = make_materials()
    bm = bmesh.new()

    angles = [-half_arc_deg + i * (2.0 * half_arc_deg / float(steps)) for i in range(steps + 1)]

    # Stepped sandstone plinth
    add_arc_band(bm, angles, R_IN - 0.05, R_OUT + 0.06, R_IN - 0.03, R_OUT + 0.03, 0.0, PLINTH_H, mat_idx=1)

    # Main battered masonry wall (Bricks 084)
    add_arc_band(bm, angles, R_IN, R_OUT, R_IN + 0.03, R_OUT - 0.03, PLINTH_H, CAP_BASE_H, mat_idx=0)

    # Coping cap trim up to exactly WALL_H (5.60m)
    add_arc_band(bm, angles, R_IN - 0.02, R_OUT + 0.02, R_IN - 0.01, R_OUT + 0.01, CAP_BASE_H, WALL_H, mat_idx=2)

    # Decorative buttress ribs
    for rib_deg in rib_degs:
        t0 = math.radians(rib_deg - 1.8)
        t1 = math.radians(rib_deg + 1.8)
        add_arc_wedge(bm, t0, t1, R_IN - 0.04, R_OUT + 0.05, R_IN - 0.01, R_OUT + 0.02, 0.0, WALL_H, mat_idx=1)

    finalize_and_export(out_name, bm, mats)


def build_straight_wall(out_name, length):
    clear_scene()
    mats = make_materials()
    bm = bmesh.new()
    thick = R_OUT - R_IN  # 0.44m
    span = length + 0.08  # +4cm overlap per end for seamless curved join

    # Stepped sandstone plinth
    add_box(bm, (0.0, 0.0, PLINTH_H * 0.5), (span + 0.04, thick + 0.11, PLINTH_H), mat_idx=1, top_scale=(1.0, 0.92))
    # Main battered masonry wall
    wall_h = CAP_BASE_H - PLINTH_H
    add_box(bm, (0.0, 0.0, PLINTH_H + wall_h * 0.5), (span, thick, wall_h), mat_idx=0, top_scale=(1.0, 0.87))
    # Coping cap trim up to exactly WALL_H (5.60m)
    cap_h = WALL_H - CAP_BASE_H
    add_box(bm, (0.0, 0.0, CAP_BASE_H + cap_h * 0.5), (span + 0.02, thick + 0.04, cap_h), mat_idx=2, top_scale=(1.0, 0.96))
    # Central buttress rib
    add_box(bm, (0.0, 0.0, WALL_H * 0.5), (0.34, thick + 0.09, WALL_H), mat_idx=1, top_scale=(0.92, 0.92))

    finalize_and_export(out_name, bm, mats)


def build_curved_wall():
    build_curved_arc("arena_wall_curved", HALF_ARC_DEG, 6, (-19.5, 19.5))


def build_broken_corner_wall():
    clear_scene()
    mats = make_materials()
    bm = bmesh.new()

    # Breach spans theta in [-10.0, +10.0] deg (~2.19m chord at R_MID, >= 2.10m clear width)
    left_angles = [-HALF_ARC_DEG, -16.4, -10.0]
    right_angles = [10.0, 16.4, HALF_ARC_DEG]
    mid_angles = [-10.0, -3.3, 3.3, 10.0]

    # Left & right intact wall wings (full height 0..4.20m)
    for wing in (left_angles, right_angles):
        add_arc_band(bm, wing, R_IN - 0.05, R_OUT + 0.06, R_IN - 0.03, R_OUT + 0.03, 0.0, PLINTH_H, mat_idx=1)
        add_arc_band(bm, wing, R_IN, R_OUT, R_IN + 0.03, R_OUT - 0.03, PLINTH_H, CAP_BASE_H, mat_idx=0)
        add_arc_band(bm, wing, R_IN - 0.02, R_OUT + 0.02, R_IN - 0.01, R_OUT + 0.01, CAP_BASE_H, WALL_H, mat_idx=2)

    # End buttress ribs at outer edges
    for rib_deg in (-19.5, 19.5):
        t0 = math.radians(rib_deg - 1.8)
        t1 = math.radians(rib_deg + 1.8)
        add_arc_wedge(bm, t0, t1, R_IN - 0.04, R_OUT + 0.05, R_IN - 0.01, R_OUT + 0.02, 0.0, WALL_H, mat_idx=1)

    # Center bottom broken sill (0.0..0.75m) with stepped masonry
    add_arc_band(bm, mid_angles, R_IN - 0.05, R_OUT + 0.06, R_IN - 0.03, R_OUT + 0.03, 0.0, PLINTH_H, mat_idx=1)
    add_arc_band(bm, [-10.0, -4.5], R_IN, R_OUT, R_IN + 0.01, R_OUT - 0.01, PLINTH_H, 0.74, mat_idx=0)
    add_arc_band(bm, [-4.5, 4.5], R_IN + 0.02, R_OUT - 0.02, R_IN + 0.03, R_OUT - 0.03, PLINTH_H, 0.64, mat_idx=0)
    add_arc_band(bm, [4.5, 10.0], R_IN, R_OUT, R_IN + 0.01, R_OUT - 0.01, PLINTH_H, 0.75, mat_idx=0)

    # Center top broken lintel (2.25..4.20m) — leaves y in [0.75, 2.25] completely clear for GunBullet
    add_arc_band(bm, [-10.0, -3.5], R_IN + 0.01, R_OUT - 0.01, R_IN + 0.02, R_OUT - 0.03, 2.24, CAP_BASE_H, mat_idx=0)
    add_arc_band(bm, [-3.5, 3.5], R_IN + 0.02, R_OUT - 0.03, R_IN + 0.03, R_OUT - 0.03, 2.42, CAP_BASE_H, mat_idx=0)
    add_arc_band(bm, [3.5, 10.0], R_IN + 0.01, R_OUT - 0.01, R_IN + 0.02, R_OUT - 0.03, 2.26, CAP_BASE_H, mat_idx=0)
    # Upper coping cap continuous across the top (3.88..4.20m)
    add_arc_band(bm, mid_angles, R_IN - 0.02, R_OUT + 0.02, R_IN - 0.01, R_OUT + 0.01, CAP_BASE_H, WALL_H, mat_idx=2)

    # Stepped curved rubble blocks along the sill & outer fracture rim (keeps >= 2.15m inner gap)
    add_arc_wedge(bm, math.radians(-10.0), math.radians(-6.5), R_IN + 0.03, R_OUT - 0.06, R_IN + 0.05, R_OUT - 0.09, 0.74, 0.92, mat_idx=1)
    add_arc_wedge(bm, math.radians(6.5), math.radians(10.0), R_IN + 0.05, R_OUT - 0.03, R_IN + 0.08, R_OUT - 0.07, 0.75, 0.90, mat_idx=1)
    add_arc_wedge(bm, math.radians(-10.0), math.radians(-7.8), R_IN + 0.02, R_OUT - 0.03, R_IN + 0.04, R_OUT - 0.05, 2.02, 2.24, mat_idx=1)
    add_arc_wedge(bm, math.radians(7.8), math.radians(10.0), R_IN + 0.02, R_OUT - 0.03, R_IN + 0.04, R_OUT - 0.05, 2.06, 2.26, mat_idx=1)

    finalize_and_export("arena_wall_broken_corner", bm, mats)


def build_gate_pillar():
    clear_scene()
    mats = make_materials()
    bm = bmesh.new()

    # Slimmer pillar matching 0.44m wall, scaled up to WALL_H (5.60m)
    # Base plinth (1.16 x 0.70 x 0.38)
    add_box(bm, (0.0, 0.0, 0.19), (1.16, 0.70, 0.38), mat_idx=1, top_scale=(0.95, 0.95))
    # Main stone shaft (1.06 x 0.62 x 4.90) from 0.38 to 5.28
    shaft_h = CAP_BASE_H - PLINTH_H
    add_box(bm, (0.0, 0.0, PLINTH_H + shaft_h * 0.5), (1.06, 0.62, shaft_h), mat_idx=0, top_scale=(0.94, 0.94))
    # Mid sandstone band
    add_box(bm, (0.0, 0.0, 2.80), (1.08, 0.64, 0.18), mat_idx=1)
    # Top stepped coping cap (reaching WALL_H = 5.60m)
    cap_h = WALL_H - CAP_BASE_H
    add_box(bm, (0.0, 0.0, CAP_BASE_H + cap_h * 0.5), (1.12, 0.66, cap_h), mat_idx=2, top_scale=(0.96, 0.96))

    finalize_and_export("arena_wall_gate_pillar", bm, mats)


def main():
    build_curved_wall()
    build_curved_arc("arena_wall_curved_half", 11.55, 3, (0.0,))
    build_curved_arc("arena_wall_curved_shoulder", 6.55, 2, ())
    build_straight_wall("arena_wall_straight_ew", 2.50)
    build_straight_wall("arena_wall_straight_ns", 2.00)
    build_broken_corner_wall()
    build_gate_pillar()
    print("✓ Built all 3 Desert V3 curved arena wall .glb models")


if __name__ == "__main__":
    main()
