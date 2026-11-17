"""
Tạo 3 bộ asset 3D cho 3 hạng Rương dùng chung tái chế cho mọi map:
  1. wood_chest   (Rương Gỗ - Thường): gỗ sồi ấm, đai sắt rèn, khóa mộc, xu vàng vừa phải
  2. silver_chest (Rương Bạc - Quý):   gỗ gụ tối, khung bạc ánh kim, ngọc sapphire cyan, đinh tán bạc
  3. gold_chest   (Rương Vàng - Hiếm): gỗ mun đỏ hoàng gia, dát vàng chạm nổi, vương miện đỉnh nắp, đá hổ phách-hồng ngọc, đầy vàng thỏi

Mỗi file .glb gồm:
  - ChestBase (thân dưới + ruột rỗng chứa vàng xu bên trong)
  - LidPivot / ChestLid (nắp vòm khớp bản lề phía sau, kèm animation NLA "open")

Chạy bằng Blender:
  blender --background --python build_tier_chests.py -- --render-preview <out_dir>
"""
from __future__ import annotations

import math
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))

try:
    import bpy
    import bmesh
    from mathutils import Euler, Matrix, Vector
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    import numpy as np
    from PIL import Image
    HAS_PIL = True
except ImportError:
    HAS_PIL = False


TIER_CONFIGS = {
    "wood": {
        "scale": (0.92, 0.92, 0.92),
        "wood_rgb": (0.48, 0.29, 0.14),
        "trim_rgb": (0.34, 0.36, 0.40),
        "trim_metallic": 0.56,
        "trim_roughness": 0.46,
        "gem_rgb": (0.95, 0.62, 0.20),
        "gem_emit": 0.0,
        "coins_tint": (0.94, 0.72, 0.22),
        "has_lid_gem": False,
        "has_lock_gem": False,
        "has_crown": False,
        "coin_count": 6,
    },
    "silver": {
        "scale": (1.0, 1.0, 1.0),
        "wood_rgb": (0.21, 0.24, 0.30),
        "trim_rgb": (0.82, 0.88, 0.95),
        "trim_metallic": 0.86,
        "trim_roughness": 0.23,
        "gem_rgb": (0.18, 0.88, 1.00),
        "gem_emit": 1.75,
        "coins_tint": (0.85, 0.90, 0.98),
        "has_lid_gem": True,
        "has_lock_gem": True,
        "has_crown": False,
        "coin_count": 10,
    },
    "gold": {
        "scale": (1.09, 1.09, 1.09),
        "wood_rgb": (0.32, 0.10, 0.09),
        "trim_rgb": (1.00, 0.78, 0.22),
        "trim_metallic": 0.88,
        "trim_roughness": 0.20,
        "gem_rgb": (1.00, 0.52, 0.14),
        "gem_emit": 2.20,
        "coins_tint": (1.00, 0.84, 0.24),
        "has_lid_gem": True,
        "has_lock_gem": True,
        "has_crown": True,
        "coin_count": 14,
    },
}


def _noise_grid(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def generate_textures_for_tier(tier: str) -> tuple[str, str, str, str]:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")

    cfg = TIER_CONFIGS[tier]
    seed_base = {"wood": 100, "silver": 200, "gold": 300}[tier]
    S = 512

    # 1. Wood planks texture
    n1 = _noise_grid(S, S, 24, seed_base + 1)
    n2 = _noise_grid(S, S, 5, seed_base + 2)
    u = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]
    v = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]
    grain = np.sin(u * 22.0 * math.pi + n1 * 4.5 + np.sin(v * 7.0) * 0.8) * 0.5 + 0.5
    plank_seams = (np.abs(np.sin(v * 4.0 * math.pi)) < 0.045)[:, 0]
    wr, wg, wb = cfg["wood_rgb"]
    warr = np.zeros((S, S, 3), dtype=np.float32)
    warr[..., 0] = wr * (0.85 + 0.35 * grain) + (n2 - 0.5) * 0.05
    warr[..., 1] = wg * (0.85 + 0.35 * grain) + (n2 - 0.5) * 0.04
    warr[..., 2] = wb * (0.85 + 0.35 * grain) + (n2 - 0.5) * 0.03
    warr[plank_seams, :] *= 0.54
    wood_p = os.path.join(HERE, f"tex_{tier}_wood.png")
    Image.fromarray((np.clip(warr, 0.0, 1.0) * 255).astype(np.uint8), "RGB").save(wood_p)

    # 2. Metal trim texture
    g1 = _noise_grid(S, S, 18, seed_base + 11)
    g2 = _noise_grid(S, S, 4, seed_base + 12)
    patina = np.clip(0.90 + (g1 - 0.5) * 0.20 + (g2 - 0.5) * 0.08, 0.70, 1.12)
    tr, tg, tb = cfg["trim_rgb"]
    tarr = np.zeros((S, S, 3), dtype=np.float32)
    tarr[..., 0] = tr * patina
    tarr[..., 1] = tg * patina
    tarr[..., 2] = tb * patina
    trim_p = os.path.join(HERE, f"tex_{tier}_trim.png")
    Image.fromarray((np.clip(tarr, 0.0, 1.0) * 255).astype(np.uint8), "RGB").save(trim_p)

    # 3. Gem texture
    G = 256
    gu = np.linspace(-1.0, 1.0, G, dtype=np.float32)[None, :]
    gv = np.linspace(-1.0, 1.0, G, dtype=np.float32)[:, None]
    rad = np.sqrt(gu * gu + gv * gv)
    glow = np.clip(1.15 - rad * 0.48, 0.45, 1.0)
    jr, jg, jb = cfg["gem_rgb"]
    jarr = np.zeros((G, G, 3), dtype=np.float32)
    core = (1.0 - np.clip(rad, 0.0, 1.0)) * 0.25
    jarr[..., 0] = jr * glow + core
    jarr[..., 1] = jg * glow + core
    jarr[..., 2] = jb * glow + core
    gem_p = os.path.join(HERE, f"tex_{tier}_gem.png")
    Image.fromarray((np.clip(jarr, 0.0, 1.0) * 255).astype(np.uint8), "RGB").save(gem_p)

    # 4. Coins/treasure interior bed texture
    c1 = _noise_grid(S, S, 10, seed_base + 21)
    rng = np.random.default_rng(seed_base + 22)
    spots = np.sin(u * 48.0 * math.pi) * np.sin(v * 48.0 * math.pi)
    cr, cg, cb = cfg["coins_tint"]
    carr = np.zeros((S, S, 3), dtype=np.float32)
    carr[..., 0] = cr * (0.82 + 0.18 * c1)
    carr[..., 1] = cg * (0.80 + 0.20 * np.abs(spots))
    carr[..., 2] = cb * (0.78 + 0.22 * c1)
    glints = rng.random((S, S)) > 0.95
    carr[glints] = np.array([1.0, 0.97, 0.85], dtype=np.float32)
    coins_p = os.path.join(HERE, f"tex_{tier}_coins.png")
    Image.fromarray((np.clip(carr, 0.0, 1.0) * 255).astype(np.uint8), "RGB").save(coins_p)

    return wood_p, trim_p, gem_p, coins_p


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(
    name: str,
    tex_path: str,
    metallic: float = 0.0,
    roughness: float = 0.75,
    emission_col: tuple[float, float, float] | None = None,
    emission_str: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(tex_path)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if emission_col is not None and emission_str > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission_col, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_str
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_box(bm: bmesh.types.BMesh, xf: Matrix, size: tuple[float, float, float], bevel: float = 0.015, mat_idx: int = 0) -> None:
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    sx, sy, sz = size
    for v in verts:
        v.co = xf @ Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.001:
        edges = list({e for f in faces for e in f.edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx


def add_cylinder(bm: bmesh.types.BMesh, xf: Matrix, radius: float, depth: float, segs: int = 12, mat_idx: int = 0) -> None:
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius,
        radius2=radius,
        depth=depth,
    )
    verts = ret["verts"]
    for v in verts:
        v.co = xf @ v.co
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx


def add_taper_body(bm: bmesh.types.BMesh, w_bot: float, w_top: float, d_bot: float, d_top: float, z0: float, z1: float, mat_idx: int = 0) -> None:
    wall_t = 0.085
    add_box(bm, Matrix.Translation((0.0, 0.0, z0 + 0.14)), (w_bot, d_bot, 0.28), bevel=0.018, mat_idx=mat_idx)
    h_wall = z1 - (z0 + 0.16)
    zc = (z0 + 0.16 + z1) * 0.5
    w_mid = (w_bot + w_top) * 0.5
    d_mid = (d_bot + d_top) * 0.5
    add_box(bm, Matrix.Translation((0.0, -d_mid * 0.5 + wall_t * 0.5, zc)), (w_mid, wall_t, h_wall), bevel=0.012, mat_idx=mat_idx)
    add_box(bm, Matrix.Translation((0.0, d_mid * 0.5 - wall_t * 0.5, zc)), (w_mid, wall_t, h_wall), bevel=0.012, mat_idx=mat_idx)
    add_box(bm, Matrix.Translation((-w_mid * 0.5 + wall_t * 0.5, 0.0, zc)), (wall_t, d_mid - wall_t * 1.2, h_wall), bevel=0.012, mat_idx=mat_idx)
    add_box(bm, Matrix.Translation((w_mid * 0.5 - wall_t * 0.5, 0.0, zc)), (wall_t, d_mid - wall_t * 1.2, h_wall), bevel=0.012, mat_idx=mat_idx)


def apply_box_uv(bm: bmesh.types.BMesh, scale: float = 0.85) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if az >= ax and az >= ay:
                lp[uv_layer].uv = (v.x * scale + 0.5, v.y * scale + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv_layer].uv = (v.y * scale + 0.5, v.z * scale + 0.5)
            else:
                lp[uv_layer].uv = (v.x * scale + 0.5, v.z * scale + 0.5)


def scale_bmesh(bm: bmesh.types.BMesh, sx: float, sy: float, sz: float) -> None:
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz


def build_base_mesh(tier: str, mats: list[bpy.types.Material]) -> bpy.types.Mesh:
    cfg = TIER_CONFIGS[tier]
    sx, sy, sz = cfg["scale"]
    bm = bmesh.new()

    # 1. Corner feet
    for xs in (-1.0, 1.0):
        for ys in (-1.0, 1.0):
            foot_w = 0.21 if tier == "gold" else 0.18
            add_box(bm, Matrix.Translation((xs * 0.65, ys * 0.37, 0.045)), (foot_w, 0.17, 0.09), bevel=0.014, mat_idx=1)

    # 2. Hollowed wooden hull
    add_taper_body(bm, 1.38, 1.44, 0.84, 0.88, 0.05, 0.56, mat_idx=0)

    # 3. Trim frame, pillars & studs (richer for silver & gold!)
    add_box(bm, Matrix.Translation((0.0, -0.425, 0.545)), (1.50, 0.065, 0.06), bevel=0.01, mat_idx=1)
    add_box(bm, Matrix.Translation((0.0, 0.425, 0.545)), (1.50, 0.065, 0.06), bevel=0.01, mat_idx=1)
    for xs in (-1.0, 1.0):
        add_box(bm, Matrix.Translation((xs * 0.72, 0.0, 0.545)), (0.065, 0.88, 0.06), bevel=0.01, mat_idx=1)
        add_box(bm, Matrix.Translation((xs * 0.71, 0.0, 0.11)), (0.05, 0.86, 0.075), bevel=0.01, mat_idx=1)
        for ys in (-1.0, 1.0):
            add_box(bm, Matrix.Translation((xs * 0.70, ys * 0.41, 0.31)), (0.095, 0.095, 0.48), bevel=0.014, mat_idx=1)
            if tier in ("silver", "gold"):
                add_box(bm, Matrix.Translation((xs * 0.745, ys * 0.41, 0.22)), (0.032, 0.042, 0.042), bevel=0.006, mat_idx=1)
                add_box(bm, Matrix.Translation((xs * 0.745, ys * 0.41, 0.34)), (0.032, 0.042, 0.042), bevel=0.006, mat_idx=1)
                add_box(bm, Matrix.Translation((xs * 0.745, ys * 0.41, 0.45)), (0.032, 0.042, 0.042), bevel=0.006, mat_idx=1)

    add_box(bm, Matrix.Translation((0.0, -0.43, 0.11)), (1.46, 0.05, 0.075), bevel=0.01, mat_idx=1)
    add_box(bm, Matrix.Translation((0.0, 0.43, 0.11)), (1.46, 0.05, 0.075), bevel=0.01, mat_idx=1)
    for xb in (-0.34, 0.34):
        add_box(bm, Matrix.Translation((xb, -0.435, 0.32)), (0.085, 0.045, 0.46), bevel=0.008, mat_idx=1)
        add_box(bm, Matrix.Translation((xb, 0.435, 0.32)), (0.085, 0.045, 0.46), bevel=0.008, mat_idx=1)

    # Extra central gold heraldic trim bar for Gold chest
    if tier == "gold":
        add_box(bm, Matrix.Translation((0.0, -0.442, 0.25)), (0.48, 0.04, 0.10), bevel=0.01, mat_idx=1)
        add_box(bm, Matrix.Translation((0.0, 0.442, 0.32)), (0.12, 0.04, 0.46), bevel=0.01, mat_idx=1)

    # 4. Side ring handles
    for xs in (-1.0, 1.0):
        add_box(bm, Matrix.Translation((xs * 0.735, 0.0, 0.34)), (0.045, 0.18, 0.16), bevel=0.01, mat_idx=1)
        add_box(bm, Matrix.Translation((xs * 0.775, 0.0, 0.27)), (0.045, 0.15, 0.045), bevel=0.012, mat_idx=1)
        for ys in (-1.0, 1.0):
            add_box(bm, Matrix.Translation((xs * 0.76, ys * 0.07, 0.31)), (0.04, 0.04, 0.09), bevel=0.008, mat_idx=1)

    # 5. Back hinges
    for xh in (-0.38, 0.38):
        add_cylinder(bm, Matrix.Translation((xh, 0.435, 0.56)) @ Matrix.Rotation(math.pi * 0.5, 4, "Y"), radius=0.055, depth=0.14, segs=10, mat_idx=1)

    # 6. Front Lock Plate (simple iron plate for wood, jewel-inlaid escutcheon for silver/gold)
    lock_w = 0.22 if tier == "wood" else (0.28 if tier == "silver" else 0.34)
    lock_h = 0.20 if tier == "wood" else (0.25 if tier == "silver" else 0.28)
    add_box(bm, Matrix.Translation((0.0, -0.455, 0.45)), (lock_w, 0.06, lock_h), bevel=0.015, mat_idx=1)
    if cfg["has_lock_gem"]:
        gem_r = 0.068 if tier == "silver" else 0.085
        add_cylinder(bm, Matrix.Translation((0.0, -0.488, 0.46)) @ Matrix.Rotation(math.pi * 0.5, 4, "X"), radius=gem_r, depth=0.042, segs=6, mat_idx=2)
    else:
        # Classic iron keyhole block
        add_box(bm, Matrix.Translation((0.0, -0.485, 0.45)), (0.05, 0.025, 0.09), bevel=0.005, mat_idx=0)

    # 7. Interior coin / treasure bed
    bed_z = 0.35 if tier == "wood" else (0.39 if tier == "silver" else 0.43)
    add_box(bm, Matrix.Translation((0.0, 0.0, bed_z)), (1.18, 0.62, 0.14), bevel=0.03, mat_idx=3)
    if tier in ("silver", "gold"):
        nuggets = [
            ((-0.34, -0.10, bed_z + 0.08), (0.26, 0.20, 0.10), 0.3),
            ((0.00, 0.04, bed_z + 0.10), (0.34, 0.24, 0.12), -0.2),
            ((0.35, -0.06, bed_z + 0.08), (0.24, 0.20, 0.10), 0.5),
        ]
        if tier == "gold":
            nuggets.extend([
                ((-0.16, 0.12, bed_z + 0.09), (0.24, 0.19, 0.11), -0.4),
                ((0.20, 0.14, bed_z + 0.08), (0.22, 0.17, 0.11), 0.25),
            ])
        for pos, nsz, rz in nuggets:
            add_box(bm, Matrix.Translation(pos) @ Matrix.Rotation(rz, 4, "Z"), nsz, bevel=0.02, mat_idx=1)

    coin_spots = [
        (-0.46, -0.18, bed_z + 0.09, 0.09, 0.035, 0.2, 0.1),
        (-0.38, 0.14, bed_z + 0.09, 0.085, 0.04, -0.3, 0.15),
        (-0.22, -0.16, bed_z + 0.12, 0.09, 0.03, 0.4, -0.1),
        (-0.08, -0.10, bed_z + 0.14, 0.085, 0.035, -0.15, 0.25),
        (0.06, -0.14, bed_z + 0.12, 0.09, 0.03, 0.25, -0.2),
        (0.24, -0.18, bed_z + 0.10, 0.08, 0.035, -0.35, 0.1),
        (0.42, 0.12, bed_z + 0.10, 0.09, 0.04, 0.15, -0.15),
        (-0.04, 0.16, bed_z + 0.14, 0.08, 0.035, 0.3, 0.2),
        (0.12, 0.06, bed_z + 0.15, 0.085, 0.03, -0.25, -0.15),
        (-0.26, 0.02, bed_z + 0.14, 0.085, 0.035, 0.18, 0.22),
        (0.32, 0.02, bed_z + 0.13, 0.085, 0.04, -0.20, 0.12),
        (0.02, -0.02, bed_z + 0.16, 0.095, 0.04, 0.12, -0.18),
        (-0.18, 0.18, bed_z + 0.11, 0.08, 0.035, 0.28, 0.1),
        (0.18, 0.16, bed_z + 0.11, 0.08, 0.035, -0.28, -0.12),
    ]
    for cx, cy, cz, cr, ch, rx, ry in coin_spots[: cfg["coin_count"]]:
        xf = Matrix.Translation((cx, cy, cz)) @ Euler((rx, ry, 0.0), "XYZ").to_matrix().to_4x4()
        add_cylinder(bm, xf, radius=cr, depth=ch, segs=10, mat_idx=3)

    if tier in ("silver", "gold"):
        add_cylinder(bm, Matrix.Translation((-0.15, -0.02, bed_z + 0.16)), radius=0.065, depth=0.08, segs=6, mat_idx=2)
        add_cylinder(bm, Matrix.Translation((0.18, -0.03, bed_z + 0.15)), radius=0.058, depth=0.075, segs=6, mat_idx=2)
    if tier == "gold":
        add_cylinder(bm, Matrix.Translation((0.02, 0.11, bed_z + 0.17)), radius=0.065, depth=0.09, segs=6, mat_idx=2)

    apply_box_uv(bm)
    scale_bmesh(bm, sx, sy, sz)
    mesh = bpy.data.meshes.new(f"{tier}_ChestBase_mesh")
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    return mesh


def build_lid_mesh(tier: str, mats: list[bpy.types.Material]) -> bpy.types.Mesh:
    cfg = TIER_CONFIGS[tier]
    sx, sy, sz = cfg["scale"]
    bm = bmesh.new()

    arch_cy = -0.42
    arch_r = 0.43
    n_slats = 7
    span_w = 1.44
    for i in range(n_slats):
        t = (i + 0.5) / n_slats - 0.5
        ang = t * math.pi * 0.92
        ly = arch_cy - math.sin(ang) * arch_r * 0.98
        lz = math.cos(ang) * arch_r * 0.84 + 0.03
        pitch = ang * 0.94
        xf = Matrix.Translation((0.0, ly, lz)) @ Matrix.Rotation(pitch, 4, "X")
        add_box(bm, xf, (span_w, 0.165, 0.085), bevel=0.012, mat_idx=0)

    for xs in (-1.0, 1.0):
        add_box(bm, Matrix.Translation((xs * 0.69, -0.42, 0.14)), (0.075, 0.78, 0.26), bevel=0.025, mat_idx=0)
        add_box(bm, Matrix.Translation((xs * 0.69, -0.42, 0.28)), (0.075, 0.52, 0.16), bevel=0.025, mat_idx=0)

    # Wood chest has 2 end straps; Silver/Gold have 4 full curved metal straps
    if tier == "wood":
        strap_xs = [(-0.695, 0.095), (0.695, 0.095)]
    else:
        strap_xs = [(-0.695, 0.105), (-0.34, 0.085), (0.34, 0.085), (0.695, 0.105)]

    for sx_pos, sw in strap_xs:
        for i in range(n_slats):
            t = (i + 0.5) / n_slats - 0.5
            ang = t * math.pi * 0.95
            ly = arch_cy - math.sin(ang) * (arch_r + 0.012) * 0.98
            lz = math.cos(ang) * (arch_r + 0.012) * 0.84 + 0.032
            pitch = ang * 0.94
            xf = Matrix.Translation((sx_pos, ly, lz)) @ Matrix.Rotation(pitch, 4, "X")
            add_box(bm, xf, (sw, 0.18, 0.105), bevel=0.01, mat_idx=1)

    # Lower rim band around lid
    add_box(bm, Matrix.Translation((0.0, -0.845, 0.03)), (1.51, 0.06, 0.075), bevel=0.01, mat_idx=1)
    add_box(bm, Matrix.Translation((0.0, 0.005, 0.03)), (1.51, 0.06, 0.075), bevel=0.01, mat_idx=1)
    for xs in (-1.0, 1.0):
        add_box(bm, Matrix.Translation((xs * 0.725, -0.42, 0.03)), (0.06, 0.88, 0.075), bevel=0.01, mat_idx=1)

    # Front Lid Clasp Tongue
    add_box(bm, Matrix.Translation((0.0, -0.875, -0.02)), (0.20, 0.055, 0.15), bevel=0.012, mat_idx=1)

    # Crest / Crown badge on lid peak
    if cfg["has_lid_gem"]:
        add_box(bm, Matrix.Translation((0.0, -0.42, 0.405)), (0.24, 0.22, 0.065), bevel=0.015, mat_idx=1)
        add_cylinder(bm, Matrix.Translation((0.0, -0.42, 0.44)), radius=0.072, depth=0.045, segs=6, mat_idx=2)
    if cfg["has_crown"]:
        # Royal 3-prong crown emblem atop the Gold chest lid
        add_box(bm, Matrix.Translation((0.0, -0.42, 0.455)), (0.44, 0.16, 0.06), bevel=0.012, mat_idx=1)
        for cx, ch in ((-0.16, 0.13), (0.0, 0.18), (0.16, 0.13)):
            add_box(bm, Matrix.Translation((cx, -0.42, 0.46 + ch * 0.5)), (0.085, 0.09, ch), bevel=0.012, mat_idx=1)
        add_cylinder(bm, Matrix.Translation((0.0, -0.42, 0.58)), radius=0.068, depth=0.055, segs=6, mat_idx=2)

    apply_box_uv(bm)
    scale_bmesh(bm, sx, sy, sz)
    mesh = bpy.data.meshes.new(f"{tier}_ChestLid_mesh")
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    return mesh


def animate_open(lid_pivot: bpy.types.Object) -> None:
    scene = bpy.context.scene
    scene.frame_start = 1
    scene.frame_end = 22
    scene.render.fps = 30

    lid_pivot.rotation_mode = "XYZ"
    action = bpy.data.actions.new("open")
    lid_pivot.animation_data_create()
    lid_pivot.animation_data.action = action

    keys = [
        (1, 0.0),
        (4, math.radians(-26.0)),
        (10, math.radians(-118.0)),
        (14, math.radians(-105.0)),
        (18, math.radians(-111.0)),
        (22, math.radians(-109.0)),
    ]
    for fr, ang in keys:
        scene.frame_set(fr)
        lid_pivot.rotation_euler = (ang, 0.0, 0.0)
        lid_pivot.keyframe_insert(data_path="rotation_euler", frame=fr)

    track = lid_pivot.animation_data.nla_tracks.new()
    track.name = "open"
    strip = track.strips.new("open", 1, action)
    strip.name = "open"
    lid_pivot.animation_data.action = None
    scene.frame_set(1)


def render_previews(out_dir: str, tier: str) -> None:
    os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    col = scene.collection
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 560
    scene.render.resolution_y = 420
    scene.view_settings.view_transform = "Standard"

    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.15, 0.16, 0.19, 1.0)
        bg.inputs[1].default_value = 0.9

    sun_d = bpy.data.lights.new("KeySun", type="SUN")
    sun_d.energy = 3.2
    sun_o = bpy.data.objects.new("KeySun", sun_d)
    sun_o.rotation_euler = Euler((math.radians(48), 0.0, math.radians(32)), "XYZ")
    col.objects.link(sun_o)

    fill_d = bpy.data.lights.new("FillLight", type="AREA")
    fill_d.energy = 30.0
    fill_o = bpy.data.objects.new("FillLight", fill_d)
    fill_o.location = (-2.2, -2.5, 2.2)
    fill_o.rotation_euler = (Vector((0, 0, 0.5)) - fill_o.location).to_track_quat("-Z", "Y").to_euler("XYZ")
    col.objects.link(fill_o)

    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 45.0
    cam_o = bpy.data.objects.new("PreviewCam", cam_d)
    col.objects.link(cam_o)
    scene.camera = cam_o

    target = Vector((0.0, 0.0, 0.48))
    views = [
        (f"{tier}_closed.png", Vector((2.25, -2.55, 1.80)), 1),
        (f"{tier}_open.png", Vector((2.25, -2.65, 1.90)), 22),
    ]
    for fname, loc, fr in views:
        scene.frame_set(fr)
        cam_o.location = loc
        cam_o.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler("XYZ")
        scene.render.filepath = os.path.join(out_dir, fname)
        bpy.ops.render.render(write_still=True)

    for obj_rm in [sun_o, fill_o, cam_o]:
        bpy.data.objects.remove(obj_rm, do_unlink=True)
    scene.frame_set(1)


def build_tier(tier: str, preview_dir: str | None) -> None:
    cfg = TIER_CONFIGS[tier]
    if HAS_PIL:
        wood_p, trim_p, gem_p, coins_p = generate_textures_for_tier(tier)
    else:
        subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
        wood_p = os.path.join(HERE, f"tex_{tier}_wood.png")
        trim_p = os.path.join(HERE, f"tex_{tier}_trim.png")
        gem_p = os.path.join(HERE, f"tex_{tier}_gem.png")
        coins_p = os.path.join(HERE, f"tex_{tier}_coins.png")

    clear_scene()
    col = bpy.context.scene.collection

    mat_wood = make_mat(f"mat_{tier}_wood", wood_p, metallic=0.0, roughness=0.76)
    mat_trim = make_mat(f"mat_{tier}_trim", trim_p, metallic=cfg["trim_metallic"], roughness=cfg["trim_roughness"])
    mat_gem = make_mat(
        f"mat_{tier}_gem",
        gem_p,
        metallic=0.1,
        roughness=0.16,
        emission_col=cfg["gem_rgb"] if cfg["gem_emit"] > 0.0 else None,
        emission_str=cfg["gem_emit"],
    )
    mat_coins = make_mat(
        f"mat_{tier}_coins",
        coins_p,
        metallic=0.80,
        roughness=0.25,
        emission_col=cfg["coins_tint"],
        emission_str=0.08 if tier == "wood" else (0.14 if tier == "silver" else 0.22),
    )
    mats = [mat_wood, mat_trim, mat_gem, mat_coins]

    base_mesh = build_base_mesh(tier, mats)
    base_obj = bpy.data.objects.new("ChestBase", base_mesh)
    col.objects.link(base_obj)

    sx, sy, sz = cfg["scale"]
    lid_pivot = bpy.data.objects.new("LidPivot", None)
    lid_pivot.empty_display_type = "PLAIN_AXES"
    lid_pivot.empty_display_size = 0.25
    lid_pivot.location = (0.0, 0.42 * sy, 0.54 * sz)
    col.objects.link(lid_pivot)

    lid_mesh = build_lid_mesh(tier, mats)
    lid_obj = bpy.data.objects.new("ChestLid", lid_mesh)
    lid_obj.parent = lid_pivot
    col.objects.link(lid_obj)

    animate_open(lid_pivot)

    if preview_dir:
        render_previews(preview_dir, tier)

    glb_path = os.path.join(HERE, f"{tier}_chest.glb")
    bpy.context.scene.frame_set(1)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=False,
        export_animations=True,
        export_nla_strips=True,
        export_yup=True,
    )
    print(f"DONE {tier}_chest -> {glb_path}")


def main() -> None:
    if "--textures" in sys.argv:
        for tier in TIER_CONFIGS:
            generate_textures_for_tier(tier)
        return

    preview_dir = None
    if "--render-preview" in sys.argv:
        idx = sys.argv.index("--render-preview")
        if idx + 1 < len(sys.argv):
            preview_dir = sys.argv[idx + 1]

    if HAS_BPY:
        for tier in ("wood", "silver", "gold"):
            build_tier(tier, preview_dir)
    else:
        for tier in TIER_CONFIGS:
            generate_textures_for_tier(tier)


if __name__ == "__main__":
    main()
