"""
Tạo asset 3D: Desert Treasure Chest (Rương Kho Báu Sa Mạc có nắp bản lề, lòng chứa vàng/hổ phách và animation mở nắp)
Thư mục nguồn: assets/models/desert/desert_treasure_chest/
Đầu ra:
  - tex_chest_wood.png (512x512 gỗ tuyết tùng tối ấm có vân thớ, rãnh ván)
  - tex_chest_gold.png (512x512 đồng/vàng cổ sa mạc có viền chạm & ánh kim)
  - tex_chest_gem.png (256x256 ngọc lam & hổ phách phát sáng)
  - tex_chest_coins.png (512x512 đống đồng vàng & đá quý bên trong rương)
  - desert_treasure_chest.blend, desert_treasure_chest.glb
Kích thước chuẩn: ~1.56m (X rộng) x 1.06m (Y cao) x 1.02m (Z sâu), đáy chạm Y=0, mặt trước +Z (Blender -Y).
Bản lề LidPivot tại Godot (0, 0.54, -0.42) = Blender (0, +0.42, 0.54).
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


def _noise_grid(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def generate_textures() -> tuple[str, str, str, str]:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")

    S = 512

    # 1. tex_chest_wood.png — richer mahogany-cedar wood planks with subtle warm highlights
    n1 = _noise_grid(S, S, 28, 911)
    n2 = _noise_grid(S, S, 5, 912)
    u = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]
    v = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]
    grain = np.sin(u * 22.0 * math.pi + n1 * 4.5 + np.sin(v * 7.0) * 0.8) * 0.5 + 0.5
    plank_seams = (np.abs(np.sin(v * 4.0 * math.pi)) < 0.045)[:, 0]
    warr = np.zeros((S, S, 3), dtype=np.float32)
    warr[..., 0] = 0.44 + grain * 0.14 + (n2 - 0.5) * 0.05
    warr[..., 1] = 0.25 + grain * 0.09 + (n2 - 0.5) * 0.04
    warr[..., 2] = 0.13 + grain * 0.05 + (n2 - 0.5) * 0.03
    warr[plank_seams, :] *= 0.58
    wood_p = os.path.join(HERE, "tex_chest_wood.png")
    Image.fromarray((np.clip(warr, 0.0, 1.0) * 255).astype(np.uint8), "RGB").save(wood_p)

    # 2. tex_chest_gold.png — burnished antique desert brass / royal gold trim
    g1 = _noise_grid(S, S, 18, 921)
    g2 = _noise_grid(S, S, 4, 922)
    patina = np.clip(0.88 + (g1 - 0.5) * 0.22 + (g2 - 0.5) * 0.10, 0.65, 1.12)
    garr = np.zeros((S, S, 3), dtype=np.float32)
    garr[..., 0] = 0.94 * patina
    garr[..., 1] = 0.72 * patina
    garr[..., 2] = 0.26 * patina
    gold_p = os.path.join(HERE, "tex_chest_gold.png")
    Image.fromarray((np.clip(garr, 0.0, 1.0) * 255).astype(np.uint8), "RGB").save(gold_p)

    # 3. tex_chest_gem.png — luminous turquoise-amber desert jewel
    G = 256
    gu = np.linspace(-1.0, 1.0, G, dtype=np.float32)[None, :]
    gv = np.linspace(-1.0, 1.0, G, dtype=np.float32)[:, None]
    rad = np.sqrt(gu * gu + gv * gv)
    glow = np.clip(1.12 - rad * 0.48, 0.45, 1.0)
    jarr = np.zeros((G, G, 3), dtype=np.float32)
    jarr[..., 0] = 0.18 * glow + 0.16 * (1.0 - np.clip(rad, 0.0, 1.0))
    jarr[..., 1] = 0.86 * glow
    jarr[..., 2] = 0.92 * glow
    gem_p = os.path.join(HERE, "tex_chest_gem.png")
    Image.fromarray((np.clip(jarr, 0.0, 1.0) * 255).astype(np.uint8), "RGB").save(gem_p)

    # 4. tex_chest_coins.png — sparkling pile of golden coins + amber nuggets
    c1 = _noise_grid(S, S, 10, 931)
    rng = np.random.default_rng(932)
    spots = np.sin(u * 48.0 * math.pi) * np.sin(v * 48.0 * math.pi)
    carr = np.zeros((S, S, 3), dtype=np.float32)
    carr[..., 0] = 0.98 * (0.85 + 0.15 * c1)
    carr[..., 1] = 0.78 * (0.82 + 0.18 * np.abs(spots))
    carr[..., 2] = 0.18 + 0.12 * c1
    glints = rng.random((S, S)) > 0.96
    carr[glints] = np.array([1.0, 0.96, 0.72], dtype=np.float32)
    coins_p = os.path.join(HERE, "tex_chest_coins.png")
    Image.fromarray((np.clip(carr, 0.0, 1.0) * 255).astype(np.uint8), "RGB").save(coins_p)

    return wood_p, gold_p, gem_p, coins_p


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, tex_path: str, metallic: float = 0.0, roughness: float = 0.75, emission_col: tuple[float, float, float] | None = None, emission_str: float = 0.0) -> bpy.types.Material:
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
    # Build tapered box walls around inner recess so the top opens cleanly to reveal gold!
    wall_t = 0.085
    # Bottom floor slab (solid)
    add_box(bm, Matrix.Translation((0.0, 0.0, z0 + 0.14)), (w_bot, d_bot, 0.28), bevel=0.018, mat_idx=mat_idx)
    # Four slightly angled walls from z0+0.18 up to z1
    h_wall = z1 - (z0 + 0.16)
    zc = (z0 + 0.16 + z1) * 0.5
    w_mid = (w_bot + w_top) * 0.5
    d_mid = (d_bot + d_top) * 0.5
    # Front (-Y) and Back (+Y)
    add_box(bm, Matrix.Translation((0.0, -d_mid * 0.5 + wall_t * 0.5, zc)), (w_mid, wall_t, h_wall), bevel=0.012, mat_idx=mat_idx)
    add_box(bm, Matrix.Translation((0.0, d_mid * 0.5 - wall_t * 0.5, zc)), (w_mid, wall_t, h_wall), bevel=0.012, mat_idx=mat_idx)
    # Left (-X) and Right (+X)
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


def build_base_mesh(mats: list[bpy.types.Material]) -> bpy.types.Mesh:
    bm = bmesh.new()
    # Base body: z = 0.05..0.56 (total height ~0.56m, feet touch z = 0.0)
    # 1. Four sturdy brass-trimmed corner feet (touching z = 0.00)
    for xs in (-1.0, 1.0):
        for ys in (-1.0, 1.0):
            add_box(bm, Matrix.Translation((xs * 0.65, ys * 0.37, 0.045)), (0.19, 0.17, 0.09), bevel=0.014, mat_idx=1)

    # 2. Hollowed chest lower wood hull (mat 0)
    add_taper_body(bm, 1.38, 1.44, 0.84, 0.88, 0.05, 0.56, mat_idx=0)

    # 3. Brass horizontal rim frame & bottom trim (mat 1)
    # Upper rim lip frame around opening
    add_box(bm, Matrix.Translation((0.0, -0.425, 0.545)), (1.50, 0.065, 0.06), bevel=0.01, mat_idx=1)
    add_box(bm, Matrix.Translation((0.0, 0.425, 0.545)), (1.50, 0.065, 0.06), bevel=0.01, mat_idx=1)
    for xs in (-1.0, 1.0):
        add_box(bm, Matrix.Translation((xs * 0.72, 0.0, 0.545)), (0.065, 0.88, 0.06), bevel=0.01, mat_idx=1)
        # Bottom skirt brass rail
        add_box(bm, Matrix.Translation((xs * 0.71, 0.0, 0.11)), (0.05, 0.86, 0.075), bevel=0.01, mat_idx=1)
        # Corner vertical brass pillars
        for ys in (-1.0, 1.0):
            add_box(bm, Matrix.Translation((xs * 0.70, ys * 0.41, 0.31)), (0.095, 0.095, 0.48), bevel=0.014, mat_idx=1)
            # Corner brass studs
            add_box(bm, Matrix.Translation((xs * 0.745, ys * 0.41, 0.24)), (0.03, 0.04, 0.04), bevel=0.006, mat_idx=1)
            add_box(bm, Matrix.Translation((xs * 0.745, ys * 0.41, 0.43)), (0.03, 0.04, 0.04), bevel=0.006, mat_idx=1)

    # Center front/back brass vertical ribs + lower brass skirt
    add_box(bm, Matrix.Translation((0.0, -0.43, 0.11)), (1.46, 0.05, 0.075), bevel=0.01, mat_idx=1)
    add_box(bm, Matrix.Translation((0.0, 0.43, 0.11)), (1.46, 0.05, 0.075), bevel=0.01, mat_idx=1)
    for xb in (-0.34, 0.34):
        add_box(bm, Matrix.Translation((xb, -0.435, 0.32)), (0.085, 0.045, 0.46), bevel=0.008, mat_idx=1)
        add_box(bm, Matrix.Translation((xb, 0.435, 0.32)), (0.085, 0.045, 0.46), bevel=0.008, mat_idx=1)

    # 4. Side ring handles (mat 1)
    for xs in (-1.0, 1.0):
        # Mounting plate
        add_box(bm, Matrix.Translation((xs * 0.735, 0.0, 0.34)), (0.045, 0.18, 0.16), bevel=0.01, mat_idx=1)
        # Octagonal handle loop bar
        add_box(bm, Matrix.Translation((xs * 0.775, 0.0, 0.27)), (0.045, 0.15, 0.045), bevel=0.012, mat_idx=1)
        for ys in (-1.0, 1.0):
            add_box(bm, Matrix.Translation((xs * 0.76, ys * 0.07, 0.31)), (0.04, 0.04, 0.09), bevel=0.008, mat_idx=1)

    # 5. Back hinge plates (Blender +Y = Godot -Z at y = +0.435)
    for xh in (-0.38, 0.38):
        add_cylinder(bm, Matrix.Translation((xh, 0.435, 0.56)) @ Matrix.Rotation(math.pi * 0.5, 4, "Y"), radius=0.055, depth=0.14, segs=10, mat_idx=1)

    # 6. Ornate Front Lock Escutcheon (Blender -Y = Godot +Z at y = -0.455)
    add_box(bm, Matrix.Translation((0.0, -0.455, 0.45)), (0.28, 0.06, 0.25), bevel=0.015, mat_idx=1)
    # Recessed lock jewel (mat 2 turquoise-amber crystal)
    add_cylinder(bm, Matrix.Translation((0.0, -0.488, 0.46)) @ Matrix.Rotation(math.pi * 0.5, 4, "X"), radius=0.068, depth=0.04, segs=6, mat_idx=2)

    # 7. Interior Gold & Amber Treasure Bed (mat 3, visible inside hollow chest & glowing when open!)
    add_box(bm, Matrix.Translation((0.0, 0.0, 0.39)), (1.18, 0.62, 0.14), bevel=0.03, mat_idx=3)
    # Sculpted mounds + crisp tilted individual gold coins & bars so interior reads with rich 3D facets!
    nuggets = [
        ((-0.34, -0.10, 0.47), (0.26, 0.20, 0.10), 0.3),
        ((0.00, 0.04, 0.49), (0.34, 0.24, 0.12), -0.2),
        ((0.35, -0.06, 0.47), (0.24, 0.20, 0.10), 0.5),
        ((-0.16, 0.12, 0.48), (0.22, 0.18, 0.10), -0.4),
        ((0.20, 0.14, 0.47), (0.20, 0.16, 0.10), 0.25),
    ]
    for pos, sz, rz in nuggets:
        add_box(bm, Matrix.Translation(pos) @ Matrix.Rotation(rz, 4, "Z"), sz, bevel=0.02, mat_idx=1)
    # Stacks & tilted coins (alternating burnished gold + bright coin gold)
    coin_spots = [
        (-0.46, -0.18, 0.48, 0.09, 0.035, 0.2, 0.1),
        (-0.38, 0.14, 0.48, 0.085, 0.04, -0.3, 0.15),
        (-0.22, -0.16, 0.52, 0.09, 0.03, 0.4, -0.1),
        (-0.08, -0.10, 0.54, 0.085, 0.035, -0.15, 0.25),
        (0.06, -0.14, 0.52, 0.09, 0.03, 0.25, -0.2),
        (0.24, -0.18, 0.49, 0.08, 0.035, -0.35, 0.1),
        (0.42, 0.12, 0.49, 0.09, 0.04, 0.15, -0.15),
        (-0.04, 0.16, 0.53, 0.08, 0.035, 0.3, 0.2),
        (0.12, 0.06, 0.55, 0.085, 0.03, -0.25, -0.15),
        (-0.26, 0.02, 0.53, 0.085, 0.035, 0.18, 0.22),
    ]
    for cx, cy, cz, cr, ch, rx, ry in coin_spots:
        xf = Matrix.Translation((cx, cy, cz)) @ Euler((rx, ry, 0.0), "XYZ").to_matrix().to_4x4()
        add_cylinder(bm, xf, radius=cr, depth=ch, segs=10, mat_idx=3)
    # Three sparkling gems nestled in the coin bed (mat 2)
    add_cylinder(bm, Matrix.Translation((-0.15, -0.02, 0.55)), radius=0.065, depth=0.08, segs=6, mat_idx=2)
    add_cylinder(bm, Matrix.Translation((0.18, -0.03, 0.54)), radius=0.058, depth=0.075, segs=6, mat_idx=2)
    add_cylinder(bm, Matrix.Translation((0.02, 0.11, 0.56)), radius=0.052, depth=0.07, segs=6, mat_idx=2)

    apply_box_uv(bm)
    mesh = bpy.data.meshes.new("ChestBase_mesh")
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    return mesh


def build_lid_mesh(mats: list[bpy.types.Material]) -> bpy.types.Mesh:
    """
    Build ChestLid geometry RELATIVE TO HINGE PIVOT at Blender (0, +0.42, +0.54)!
    So local y goes from +0.02 (rear hinge edge) forward to -0.86 (front lip),
    and local z starts at 0.0 (resting seam height) arching up to +0.40 m!
    """
    bm = bmesh.new()

    # Barrel arch of 7 curved wooden staves (center of arc at y = -0.42, z = 0.0)
    arch_cy = -0.42
    arch_r = 0.43
    n_slats = 7
    span_w = 1.44
    for i in range(n_slats):
        t = (i + 0.5) / n_slats - 0.5  # -0.5 .. +0.5
        ang = t * math.pi * 0.92       # front to back arc
        ly = arch_cy - math.sin(ang) * arch_r * 0.98
        lz = math.cos(ang) * arch_r * 0.84 + 0.03
        pitch = ang * 0.94
        xf = Matrix.Translation((0.0, ly, lz)) @ Matrix.Rotation(pitch, 4, "X")
        add_box(bm, xf, (span_w, 0.165, 0.085), bevel=0.012, mat_idx=0)

    # Side semicircular wooden end caps closing left/right arch
    for xs in (-1.0, 1.0):
        add_box(bm, Matrix.Translation((xs * 0.69, -0.42, 0.14)), (0.075, 0.78, 0.26), bevel=0.025, mat_idx=0)
        add_box(bm, Matrix.Translation((xs * 0.69, -0.42, 0.28)), (0.075, 0.52, 0.16), bevel=0.025, mat_idx=0)

    # 3 Curved Brass Straps wrapping across the arch (Left, Center-Pair, Right)
    strap_xs = [(-0.695, 0.105), (-0.34, 0.085), (0.34, 0.085), (0.695, 0.105)]
    for sx, sw in strap_xs:
        for i in range(n_slats):
            t = (i + 0.5) / n_slats - 0.5
            ang = t * math.pi * 0.95
            ly = arch_cy - math.sin(ang) * (arch_r + 0.012) * 0.98
            lz = math.cos(ang) * (arch_r + 0.012) * 0.84 + 0.032
            pitch = ang * 0.94
            xf = Matrix.Translation((sx, ly, lz)) @ Matrix.Rotation(pitch, 4, "X")
            add_box(bm, xf, (sw, 0.18, 0.105), bevel=0.01, mat_idx=1)

    # Lower brass skirt band around the lid rim
    add_box(bm, Matrix.Translation((0.0, -0.845, 0.03)), (1.51, 0.06, 0.075), bevel=0.01, mat_idx=1)
    add_box(bm, Matrix.Translation((0.0, 0.005, 0.03)), (1.51, 0.06, 0.075), bevel=0.01, mat_idx=1)
    for xs in (-1.0, 1.0):
        add_box(bm, Matrix.Translation((xs * 0.725, -0.42, 0.03)), (0.06, 0.88, 0.075), bevel=0.01, mat_idx=1)

    # Front Lid Clasp Tongue (overlaps chest lock slightly when closed, rotates up with lid!)
    add_box(bm, Matrix.Translation((0.0, -0.875, -0.02)), (0.20, 0.055, 0.15), bevel=0.012, mat_idx=1)
    # Crest diamond badge on top peak of lid
    add_box(bm, Matrix.Translation((0.0, -0.42, 0.405)), (0.22, 0.20, 0.06), bevel=0.015, mat_idx=1)
    add_cylinder(bm, Matrix.Translation((0.0, -0.42, 0.435)), radius=0.065, depth=0.04, segs=6, mat_idx=2)

    apply_box_uv(bm)
    mesh = bpy.data.meshes.new("ChestLid_mesh")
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

    # Blender Y-back / -Y-front: rotating NEGATIVE around X tilts local -Y (front lip) UP and BACK!
    keys = [
        (1, 0.0),
        (4, math.radians(-26.0)),
        (10, math.radians(-118.0)),  # crisp energetic overshoot!
        (14, math.radians(-105.0)),
        (18, math.radians(-111.0)),
        (22, math.radians(-109.0)),
    ]
    for fr, ang in keys:
        scene.frame_set(fr)
        lid_pivot.rotation_euler = (ang, 0.0, 0.0)
        lid_pivot.keyframe_insert(data_path="rotation_euler", frame=fr)

    # Push into NLA strip named "open" so glTF exports animation reliably
    track = lid_pivot.animation_data.nla_tracks.new()
    track.name = "open"
    strip = track.strips.new("open", 1, action)
    strip.name = "open"
    lid_pivot.animation_data.action = None
    scene.frame_set(1)


def render_previews(out_dir: str, lid_pivot: bpy.types.Object) -> None:
    os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    col = scene.collection
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 480
    scene.view_settings.view_transform = "Standard"

    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.17, 0.15, 0.13, 1.0)
        bg.inputs[1].default_value = 0.9

    sun_d = bpy.data.lights.new("KeySun", type="SUN")
    sun_d.energy = 3.2
    sun_o = bpy.data.objects.new("KeySun", sun_d)
    sun_o.rotation_euler = Euler((math.radians(48), 0.0, math.radians(32)), "XYZ")
    col.objects.link(sun_o)

    fill_d = bpy.data.lights.new("FillLight", type="AREA")
    fill_d.energy = 28.0
    fill_o = bpy.data.objects.new("FillLight", fill_d)
    fill_o.location = (-2.2, -2.5, 2.2)
    fill_o.rotation_euler = (Vector((0, 0, 0.5)) - fill_o.location).to_track_quat("-Z", "Y").to_euler("XYZ")
    col.objects.link(fill_o)

    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 45.0
    cam_o = bpy.data.objects.new("PreviewCam", cam_d)
    col.objects.link(cam_o)
    scene.camera = cam_o

    target = Vector((0.0, 0.0, 0.45))
    views = [
        ("three_quarter.png", Vector((2.2, -2.5, 1.75)), 1),
        ("front.png", Vector((0.0, -3.0, 0.85)), 1),
        ("side.png", Vector((3.0, 0.0, 0.85)), 1),
        ("top.png", Vector((0.0, -0.05, 3.2)), 1),
        ("open_three_quarter.png", Vector((2.2, -2.6, 1.85)), 22),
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


def build_model() -> None:
    if HAS_PIL:
        wood_p, gold_p, gem_p, coins_p = generate_textures()
    else:
        subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
        wood_p = os.path.join(HERE, "tex_chest_wood.png")
        gold_p = os.path.join(HERE, "tex_chest_gold.png")
        gem_p = os.path.join(HERE, "tex_chest_gem.png")
        coins_p = os.path.join(HERE, "tex_chest_coins.png")

    clear_scene()
    col = bpy.context.scene.collection

    mat_wood = make_mat("mat_chest_wood", wood_p, metallic=0.0, roughness=0.76)
    mat_gold = make_mat("mat_chest_gold", gold_p, metallic=0.72, roughness=0.32)
    mat_gem = make_mat("mat_chest_gem", gem_p, metallic=0.1, roughness=0.18, emission_col=(0.15, 0.85, 0.92), emission_str=1.6)
    mat_coins = make_mat("mat_chest_coins", coins_p, metallic=0.82, roughness=0.24, emission_col=(0.95, 0.72, 0.16), emission_str=0.14)
    mats = [mat_wood, mat_gold, mat_gem, mat_coins]

    base_mesh = build_base_mesh(mats)
    base_obj = bpy.data.objects.new("ChestBase", base_mesh)
    col.objects.link(base_obj)

    lid_pivot = bpy.data.objects.new("LidPivot", None)
    lid_pivot.empty_display_type = "PLAIN_AXES"
    lid_pivot.empty_display_size = 0.25
    # Blender (0, +0.42, +0.54) -> Godot (0, +0.54, -0.42)
    lid_pivot.location = (0.0, 0.42, 0.54)
    col.objects.link(lid_pivot)

    lid_mesh = build_lid_mesh(mats)
    lid_obj = bpy.data.objects.new("ChestLid", lid_mesh)
    lid_obj.parent = lid_pivot
    col.objects.link(lid_obj)

    animate_open(lid_pivot)

    if "--render-preview" in sys.argv:
        idx = sys.argv.index("--render-preview")
        if idx + 1 < len(sys.argv):
            render_previews(sys.argv[idx + 1], lid_pivot)

    blend_path = os.path.join(HERE, "desert_treasure_chest.blend")
    glb_path = os.path.join(HERE, "desert_treasure_chest.glb")
    bpy.context.scene.frame_set(1)
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=False,
        export_animations=True,
        export_nla_strips=True,
        export_yup=True,
    )
    print("DONE desert_treasure_chest ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
