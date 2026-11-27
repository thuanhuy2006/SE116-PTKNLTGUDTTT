"""
Build 3 stylized low-poly 3D assets for SubmergedMonolithBridge (Bridge_SongBac_Crossroads):
  1. monolith_bridge_abutment.glb  - Low carved sandstone bridgehead + squat bollards + bronze chains
  2. monolith_bridge_slab.glb      - Carved sandstone monolith slab w/ stepped wet base, low curbs & RuneGlow
  3. monolith_rune_conduit.glb     - Inlaid sandstone conduit tile connecting East switch to East abutment

Note: Principled BSDF Base Color in Blender expects LINEAR RGB (sRGB converted via c^2.2),
matching Desert V3 sandstone/terracotta tones (`C_ROCK_MAIN` / `sandstone_paving_v3`).

Run via Blender 5.2:
  "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" --background --python tools/build_monolith_bridge_assets.py
"""
from __future__ import annotations

import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


OUT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets", "models", "desert", "v3_kit"))


def srgb_rgba(r: float, g: float, b: float, a: float = 1.0) -> tuple[float, float, float, float]:
    def to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (to_lin(r), to_lin(g), to_lin(b), a)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(
    name: str,
    rgba: tuple[float, float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.88,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_beveled_box(
    bm: bmesh.types.BMesh,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    bevel: float = 0.04,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    taper_top: float = 1.0,
    mat_index: int = 0,
) -> None:
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    sx, sy, sz = size
    for v in tmp.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz
        if taper_top != 1.0 and v.co.z > 0.0:
            v.co.x *= taper_top
            v.co.y *= taper_top
    if bevel > 0.001:
        bmesh.ops.bevel(
            tmp,
            geom=list(tmp.edges),
            offset=bevel,
            segments=1,
            profile=0.5,
            affect="EDGES",
        )
    rot_mat = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    trans_mat = Matrix.Translation(Vector(center))
    xform = trans_mat @ rot_mat
    bmesh.ops.transform(tmp, matrix=xform, verts=tmp.verts)
    for f in tmp.faces:
        f.material_index = mat_index
        f.smooth = False

    vert_map = {v: bm.verts.new(v.co) for v in tmp.verts}
    for f in tmp.faces:
        try:
            nf = bm.faces.new([vert_map[v] for v in f.verts])
            nf.material_index = f.material_index
            nf.smooth = False
        except ValueError:
            pass
    tmp.free()


def add_cylinder(
    bm: bmesh.types.BMesh,
    center: tuple[float, float, float],
    radius1: float,
    radius2: float,
    depth: float,
    segments: int = 8,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_index: int = 0,
) -> None:
    tmp = bmesh.new()
    bmesh.ops.create_cone(
        tmp,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
    )
    rot_mat = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    trans_mat = Matrix.Translation(Vector(center))
    bmesh.ops.transform(tmp, matrix=trans_mat @ rot_mat, verts=tmp.verts)
    for f in tmp.faces:
        f.material_index = mat_index
        f.smooth = False

    vert_map = {v: bm.verts.new(v.co) for v in tmp.verts}
    for f in tmp.faces:
        try:
            nf = bm.faces.new([vert_map[v] for v in f.verts])
            nf.material_index = f.material_index
            nf.smooth = False
        except ValueError:
            pass
    tmp.free()


def finalize_mesh_obj(
    name: str,
    bm: bmesh.types.BMesh,
    materials: list[bpy.types.Material],
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for m in materials:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def shared_palette() -> dict[str, bpy.types.Material]:
    return {
        "sandstone_main": make_material("mat_sandstone_main", srgb_rgba(0.75, 0.56, 0.34), 0.0, 0.88),
        "sandstone_dark": make_material("mat_sandstone_dark", srgb_rgba(0.52, 0.36, 0.19), 0.0, 0.90),
        "wet_stone": make_material("mat_wet_stone", srgb_rgba(0.35, 0.25, 0.14), 0.0, 0.72),
        "ancient_bronze": make_material("mat_ancient_bronze", srgb_rgba(0.56, 0.42, 0.20), 0.65, 0.40),
        "rune_inlay": make_material("mat_rune_inlay", srgb_rgba(0.20, 0.36, 0.36), 0.15, 0.42),
    }


def export_glb(filename: str) -> str:
    os.makedirs(OUT_DIR, exist_ok=True)
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        use_selection=False,
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"Exported: {out_path}")
    return out_path


def build_abutment() -> None:
    """
    Blender +X -> Godot +X, Blender +Y -> Godot -Z (riverward), Blender +Z -> Godot +Y.
    Apron top sits at +0.04m above ground so it never Z-fights with the y=5.0 terrain.
    """
    reset_scene()
    pal = shared_palette()
    stone_mats = [pal["sandstone_main"], pal["sandstone_dark"], pal["wet_stone"], pal["ancient_bronze"]]

    bm = bmesh.new()
    # Raised sandstone threshold apron (top = +0.04m, bottom = -0.34m) — no Z-fighting with y=5.0 terrain
    add_beveled_box(bm, (0.0, 0.0, -0.15), (4.16, 1.88, 0.38), bevel=0.05, mat_index=0)
    # Beveled bank entry step apron on -Y side (y=-0.92, top = +0.025m)
    add_beveled_box(bm, (0.0, -0.94, -0.05), (3.80, 0.34, 0.15), bevel=0.04, mat_index=1)
    # Submerged foundation skirt reaching down to -0.60m
    add_beveled_box(bm, (0.0, 0.14, -0.44), (4.38, 1.62, 0.32), bevel=0.04, mat_index=2)
    # Bronze threshold lip at riverward edge (+Y = +0.90)
    add_beveled_box(bm, (0.0, 0.90, 0.00), (3.80, 0.16, 0.12), bevel=0.02, mat_index=3)

    # Twin squat side bollards at X = +-2.05m, top height = +1.42m (<= 1.45m!)
    for sx in (-1.0, 1.0):
        bx = sx * 2.05
        add_beveled_box(bm, (bx, -0.05, 0.16), (0.82, 1.25, 0.36), bevel=0.04, mat_index=1)
        add_beveled_box(bm, (bx, -0.05, 0.80), (0.64, 0.88, 0.92), bevel=0.05, taper_top=0.84, mat_index=0)
        add_beveled_box(bm, (bx, -0.05, 1.31), (0.58, 0.78, 0.11), bevel=0.02, mat_index=3)
        add_beveled_box(bm, (bx, -0.05, 1.40), (0.36, 0.48, 0.08), bevel=0.02, taper_top=0.68, mat_index=1)

        # Diagonal bronze anchor chain sloping from bollard river-face down into river water
        p0 = Vector((bx * 0.92, 0.34, 0.58))
        p1 = Vector((bx * 0.90, 1.26, -0.45))
        chain_vec = p1 - p0
        link_count = 7
        for k in range(link_count):
            t = (k + 0.5) / link_count
            lp = p0.lerp(p1, t)
            pitch = -math.atan2(chain_vec.z, chain_vec.y)
            roll = (math.pi * 0.35) if (k % 2 == 0) else (-math.pi * 0.15)
            add_beveled_box(
                bm,
                (lp.x, lp.y, lp.z),
                (0.11, 0.24, 0.10),
                bevel=0.02,
                rot_euler=(pitch, roll, 0.0),
                mat_index=3,
            )

    finalize_mesh_obj("AbutmentStone", bm, stone_mats)

    rbm = bmesh.new()
    add_beveled_box(rbm, (0.0, 0.60, 0.042), (1.35, 0.18, 0.03), bevel=0.008, mat_index=0)
    for sx in (-1.0, 1.0):
        bx = sx * 2.05
        add_beveled_box(rbm, (bx, -0.05, 0.88), (0.68, 0.22, 0.16), bevel=0.01, mat_index=0)
        add_cylinder(rbm, (bx - sx * 0.29, -0.05, 0.58), 0.10, 0.10, 0.06, segments=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_index=0)
    finalize_mesh_obj("RuneGlow", rbm, [pal["rune_inlay"]])

    export_glb("monolith_bridge_abutment.glb")


def build_slab() -> None:
    """
    Single warm sandstone monolith slab:
      - X = 3.80m, Y = 2.38m, deck top flush at Blender z = 0.0 (Godot y = 0.0)
      - Darker outer curb ridges up to +0.18m (peek subtly near water surface when locked at -0.54m)
      - Stepped wet-stone pillar underside down to -1.65m
    """
    reset_scene()
    pal = shared_palette()
    stone_mats = [pal["sandstone_main"], pal["sandstone_dark"], pal["wet_stone"], pal["ancient_bronze"]]

    bm = bmesh.new()
    # Top walkable sandstone deck
    add_beveled_box(bm, (0.0, 0.0, -0.14), (3.80, 2.38, 0.28), bevel=0.04, mat_index=0)
    # Recessed decorative stone seam insets (subtle +0.01m above deck, warm sandstone_dark frame)
    add_beveled_box(bm, (0.0, 0.0, -0.02), (2.75, 1.85, 0.06), bevel=0.02, mat_index=0)

    # Outer beveled curb ridges (top = +0.18m so wet crests peek subtly at water surface when locked)
    for sx in (-1.0, 1.0):
        add_beveled_box(bm, (sx * 1.72, 0.0, 0.09), (0.36, 2.26, 0.18), bevel=0.04, taper_top=0.80, mat_index=1)
        for sy in (-0.72, 0.72):
            add_beveled_box(bm, (sx * 1.88, sy, -0.02), (0.10, 0.24, 0.18), bevel=0.02, mat_index=3)

    # Stepped carved pillar column beneath the deck down to -1.65m
    add_beveled_box(bm, (0.0, 0.0, -0.52), (3.34, 2.02, 0.52), bevel=0.05, mat_index=1)
    add_beveled_box(bm, (0.0, 0.0, -1.00), (2.82, 1.66, 0.52), bevel=0.05, mat_index=2)
    add_beveled_box(bm, (0.0, 0.0, -1.44), (2.40, 1.38, 0.42), bevel=0.04, mat_index=2)

    finalize_mesh_obj("SlabStone", bm, stone_mats)

    rbm = bmesh.new()
    add_cylinder(rbm, (0.0, 0.0, 0.010), 0.34, 0.34, 0.03, segments=8, mat_index=0)
    for sx in (-1.0, 1.0):
        add_beveled_box(rbm, (sx * 1.18, 0.0, 0.008), (0.13, 1.98, 0.03), bevel=0.005, mat_index=0)
        add_beveled_box(rbm, (sx * 1.72, 0.0, 0.165), (0.12, 0.68, 0.03), bevel=0.005, mat_index=0)
    finalize_mesh_obj("RuneGlow", rbm, [pal["rune_inlay"]])

    export_glb("monolith_bridge_slab.glb")


def build_conduit() -> None:
    """
    Low inlaid sandstone conduit tile connecting switch to East abutment (no Z-fighting):
      - X = 0.88m, Y = 0.96m, Z from -0.15m to +0.08m (height = 0.23m > 0.20m)
    """
    reset_scene()
    pal = shared_palette()
    stone_mats = [pal["sandstone_main"], pal["sandstone_dark"], pal["ancient_bronze"]]

    bm = bmesh.new()
    add_beveled_box(bm, (0.0, 0.0, -0.05), (0.88, 0.96, 0.20), bevel=0.03, mat_index=1)
    for sx in (-1.0, 1.0):
        add_beveled_box(bm, (sx * 0.30, 0.0, 0.03), (0.26, 0.92, 0.10), bevel=0.025, mat_index=0)
    for sy in (-0.40, 0.40):
        add_beveled_box(bm, (0.0, sy, 0.025), (0.76, 0.11, 0.07), bevel=0.015, mat_index=2)
    finalize_mesh_obj("ConduitStone", bm, stone_mats)

    rbm = bmesh.new()
    add_beveled_box(rbm, (0.0, 0.0, 0.042), (0.20, 0.82, 0.05), bevel=0.008, mat_index=0)
    finalize_mesh_obj("RuneGlow", rbm, [pal["rune_inlay"]])

    export_glb("monolith_rune_conduit.glb")


def main() -> None:
    build_abutment()
    build_slab()
    build_conduit()


if __name__ == "__main__":
    main()
