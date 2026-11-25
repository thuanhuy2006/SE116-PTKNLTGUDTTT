"""
Tạo asset 3D: Aqueduct Rotatable Trough (Trụ Máng Nước Xoay Chữ L gắn Cánh Tay Đòn Bắn Súng)
Thư mục nguồn: assets/models/desert/aqueduct_rotatable_trough/
Đầu ra:
  - tex_rot_pillar_stone.png (512x512 đá sa thạch chạm khắc trụ tròn + vệt ẩm lòng máng chữ L)
  - tex_rot_bronze_gear.png  (512x512 bánh răng đồng cổ 12 răng + đai vòng đệm)
  - tex_paddle_target.png    (512x512 bia mục tiêu đồng tâm ngọc lam - vàng cho súng)
  - aqueduct_rotatable_trough.blend, aqueduct_rotatable_trough.glb

Cấu trúc sub-object trong .glb (export_apply=True, export_yup=True):
  - PedestalBase  : bệ đá sa thạch bậc thang + vòng đệm đồng cổ cố định tại (0, 0, 0), z = 0.00..1.45m
  - RotatableHead : cụm đầu xoay đặt tâm tại Blender (0, 0, 1.45) -> Godot (0, 1.45, 0), z_world = 1.45..3.80m:
      * Trụ đá tròn trung tâm (r = 0.68m, z_world = 1.45..2.55m)
      * 2 cánh tay đòn ngang dọc ±X (x = ±0.68..±1.65m, z_world = 2.15..2.35m) + 2 bia mục tiêu bắn súng 2 mặt
      * Máng nước đá chữ L 90° trên đỉnh (z_world = 2.55..3.50m, đáy lòng máng z_world = 2.80m, lòng rộng 1.00m,
        thành ngoài rộng 1.60m; nhánh A mở hướng +Y Blender / -Z Godot tới +1.80m, nhánh B mở hướng +X tới +1.80m)
      * Khung vòm đồng cổ trang trí góc chữ L trên đỉnh (z_world = 3.50..3.80m)
  - BronzeGear    : con trực tiếp của RotatableHead, vòng bánh răng đồng 12 răng (z_world = 2.05..2.45m)
"""
from __future__ import annotations

import math
import os
import subprocess
import sys

import numpy as np

try:
    import bpy
    import bmesh
    from mathutils import Matrix, Vector
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    from PIL import Image, ImageDraw, ImageFilter
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

HERE = os.path.dirname(os.path.abspath(__file__))

# Shared architectural constants (Blender Z-up meters)
COLLAR_Z = 1.45
TROUGH_BASE_Z = 2.55
TROUGH_FLOOR_Z = 2.80
TROUGH_TOP_Z = 3.50
OUTER_HALF = 0.80
INNER_HALF = 0.50
ARM_END = 1.80


def _noise_grid(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def generate_textures() -> tuple[str, str, str]:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")

    S = 512
    u = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]
    v_down = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]  # 0 top row, 1 bottom row
    v_up = 1.0 - v_down  # Blender UV v: 0 bottom, 1 top

    # 1. tex_rot_pillar_stone.png:
    #    - Lower half (v_up in [0.00, 0.48]): bright warm sunlit desert sandstone ashlar + fluted column bands
    #    - Upper half (v_up in [0.50, 1.00]): inner trough masonry with crisp damp/mineral wet channel stain
    n1 = _noise_grid(S, S, 24, 801)
    n2 = _noise_grid(S, S, 6, 802)
    grain = (n1 - 0.5) * 0.11 + (n2 - 0.5) * 0.055

    sarr = np.zeros((S, S, 3), dtype=np.float32)
    sarr[..., 0] = 0.88 + grain
    sarr[..., 1] = 0.72 + grain * 0.88
    sarr[..., 2] = 0.49 + grain * 0.65

    # Vertical carved sandstone column fluting in v_up in [0.22, 0.45]
    flute_band = np.clip(1.0 - np.abs(v_up - 0.335) / 0.115, 0.0, 1.0)
    flutes = np.sin(u * 16.0 * math.pi) * 0.065 * flute_band
    sarr[..., 0] += flutes
    sarr[..., 1] += flutes * 0.85
    sarr[..., 2] += flutes * 0.60

    # Slight pale sand weathering right at ground level (v_up < 0.07)
    dust = np.clip((0.07 - v_up) / 0.07, 0.0, 1.0) * 0.08
    sarr[..., 0] += dust * 0.6
    sarr[..., 1] += dust * 0.5
    sarr[..., 2] += dust * 0.35

    # Wet water channel stain inside upper trough zone (v_up in [0.50, 0.80])
    waterline = 0.76 + 0.020 * np.sin(u * 6.0 * math.pi + n1 * 2.4)
    in_trough_band = (v_up >= 0.49).astype(np.float32)
    wet_mask = np.clip((waterline - v_up) / 0.065, 0.0, 1.0) * in_trough_band
    tide_rim = np.exp(-((v_up - waterline) / 0.016) ** 2) * in_trough_band
    mineral_streak = np.clip(np.sin(u * 14.0 * math.pi + n2 * 3.0) * 0.5 + 0.5, 0.0, 1.0) * wet_mask

    sarr[..., 0] = sarr[..., 0] * (1.0 - wet_mask * 0.52 - tide_rim * 0.22) + mineral_streak * 0.02
    sarr[..., 1] = sarr[..., 1] * (1.0 - wet_mask * 0.36 - tide_rim * 0.16) + mineral_streak * 0.08
    sarr[..., 2] = sarr[..., 2] * (1.0 - wet_mask * 0.16 - tide_rim * 0.06) + mineral_streak * 0.12

    simg = Image.fromarray(np.clip(sarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(simg, "RGBA")

    # Ashlar block mortar lines & sunlit highlights in lower half (y_img = 266..512)
    for row_idx, y0 in enumerate(range(274, S, 58)):
        sd.line([(0, y0), (S, y0)], fill=(116, 78, 42, 185), width=4)
        sd.line([(0, y0 + 4), (S, y0 + 4)], fill=(252, 224, 174, 130), width=2)
        off = 64 if row_idx % 2 else 0
        for x0 in range(off, S, 128):
            sd.line([(x0, y0), (x0, min(S, y0 + 58))], fill=(120, 82, 44, 165), width=3)
            sd.line([(x0 + 3, y0 + 4), (x0 + 3, min(S, y0 + 54))], fill=(250, 220, 170, 105), width=2)

    # Inner channel wet stone masonry seams (y_img = 0..256; keep bottom v_up ~ 0.52..0.64 smooth mottled wet stone for floor bed)
    sd.rectangle([0, 252, S, 262], fill=(92, 64, 34, 210))
    for y0 in (56, 132):
        sd.line([(0, y0), (S, y0)], fill=(58, 48, 36, 125), width=3)
    for x0 in range(64, S, 128):
        sd.line([(x0, 0), (x0, 175)], fill=(58, 48, 36, 105), width=3)

    simg = simg.filter(ImageFilter.SMOOTH)
    stone_p = os.path.join(HERE, "tex_rot_pillar_stone.png")
    simg.save(stone_p)

    # 2. tex_rot_bronze_gear.png:
    #    Strong contrast vs sunlit sandstone: deep oiled bronze body + bright gold beveled rims & rivets + verdigris patina
    #    - Upper half (v_up in [0.50, 1.00]): beveled antique bronze gear teeth
    #    - Lower half (v_up in [0.00, 0.50]): riveted dark bronze collar bands & trims
    mn1 = _noise_grid(S, S, 18, 811)
    mn2 = _noise_grid(S, S, 5, 812)
    hammer = np.clip(0.95 + (mn1 - 0.5) * 0.22 + (mn2 - 0.5) * 0.14, 0.62, 1.24)
    patina = np.clip((mn1 - 0.62) * 2.4, 0.0, 0.34)

    gear_stripe = np.sin(u * 24.0 * math.pi) * 0.06 * (v_up >= 0.50).astype(np.float32)
    bevel_sheen = (1.0 - np.abs(v_up - 0.75) * 3.5).clip(0.0, 1.0) * 0.10

    barr = np.zeros((S, S, 3), dtype=np.float32)
    barr[..., 0] = (0.44 * hammer + gear_stripe + bevel_sheen) * (1.0 - patina) + 0.14 * patina
    barr[..., 1] = (0.29 * hammer + gear_stripe * 0.8 + bevel_sheen * 0.85) * (1.0 - patina) + 0.54 * patina
    barr[..., 2] = (0.13 * hammer + gear_stripe * 0.4 + bevel_sheen * 0.45) * (1.0 - patina) + 0.48 * patina

    bimg = Image.fromarray(np.clip(barr * 255, 0, 255).astype(np.uint8), mode="RGB")
    bd = ImageDraw.Draw(bimg, "RGBA")
    # Bright burnished gold-brass trim bands & dark oil grooves so gear teeth & collars read crisply
    bd.rectangle([0, 246, S, 266], fill=(32, 20, 10, 235))
    bd.rectangle([0, 16, S, 36], fill=(224, 174, 72, 215))
    bd.rectangle([0, 36, S, 48], fill=(34, 22, 10, 210))
    bd.rectangle([0, 210, S, 222], fill=(34, 22, 10, 210))
    bd.rectangle([0, 222, S, 242], fill=(224, 174, 72, 215))

    bd.rectangle([0, 274, S, 294], fill=(214, 164, 68, 210))
    bd.rectangle([0, 294, S, 306], fill=(36, 24, 12, 205))
    bd.rectangle([0, 462, S, 474], fill=(36, 24, 12, 205))
    bd.rectangle([0, 474, S, 496], fill=(214, 164, 68, 210))

    # Gear tooth edge highlights in upper half
    for gx in range(0, S, 42):
        bd.rectangle([gx, 48, gx + 10, 210], fill=(36, 22, 10, 130))
        bd.line([(gx + 13, 48), (gx + 13, 210)], fill=(242, 198, 98, 165), width=3)
    # Bright gold rivets in lower half
    for rx in range(32, S, 64):
        for ry in (344, 418):
            bd.ellipse([rx - 10, ry - 10, rx + 10, ry + 10], fill=(32, 20, 10, 235))
            bd.ellipse([rx - 7, ry - 7, rx + 7, ry + 7], fill=(238, 188, 84, 250))
            bd.ellipse([rx - 4, ry - 5, rx + 1, ry], fill=(255, 234, 166, 215))
    bronze_p = os.path.join(HERE, "tex_rot_bronze_gear.png")
    bimg.save(bronze_p)

    # 3. tex_paddle_target.png:
    #    Glowing turquoise-cyan & gold concentric target emblem for gun aiming
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cx = (xx - S * 0.5) / (S * 0.48)
    cy = (yy - S * 0.5) / (S * 0.48)
    rr = np.sqrt(cx * cx + cy * cy)
    ang = np.arctan2(cy, cx)

    tarr = np.zeros((S, S, 3), dtype=np.float32)
    tarr[..., 0] = 0.56
    tarr[..., 1] = 0.39
    tarr[..., 2] = 0.14

    m_rim_dark = (rr <= 0.96) & (rr > 0.87)
    m_gold_outer = (rr <= 0.87) & (rr > 0.77)
    m_cyan_outer = (rr <= 0.77) & (rr > 0.58)
    m_teal_mid = (rr <= 0.58) & (rr > 0.46)
    m_gold_inner = (rr <= 0.46) & (rr > 0.34)
    m_dark_ring = (rr <= 0.34) & (rr > 0.25)
    m_core = rr <= 0.25

    tarr[m_rim_dark] = [0.18, 0.12, 0.07]
    tarr[m_gold_outer] = [0.92, 0.72, 0.24]
    ring_glow = np.clip(1.0 - np.abs(rr - 0.675) / 0.11, 0.0, 1.0)
    tarr[m_cyan_outer, 0] = 0.08 + 0.18 * ring_glow[m_cyan_outer]
    tarr[m_cyan_outer, 1] = 0.80 + 0.18 * ring_glow[m_cyan_outer]
    tarr[m_cyan_outer, 2] = 0.82 + 0.16 * ring_glow[m_cyan_outer]
    tarr[m_teal_mid] = [0.06, 0.30, 0.34]
    tarr[m_gold_inner] = [0.96, 0.76, 0.26]
    tarr[m_dark_ring] = [0.05, 0.18, 0.22]
    core_falloff = np.clip(1.0 - rr / 0.25, 0.0, 1.0)
    tarr[m_core, 0] = 0.22 + 0.62 * (core_falloff[m_core] ** 1.4)
    tarr[m_core, 1] = 0.92 + 0.08 * core_falloff[m_core]
    tarr[m_core, 2] = 0.94 + 0.06 * core_falloff[m_core]

    ticks = (np.abs(np.sin(ang * 4.0)) < 0.08) & (rr > 0.45) & (rr < 0.87)
    tarr[ticks] = [0.95, 0.76, 0.28]

    tn = _noise_grid(S, S, 8, 821)
    tarr = np.clip(tarr * (0.94 + (tn[..., None] - 0.5) * 0.08), 0.0, 1.0)

    timg = Image.fromarray((tarr * 255).astype(np.uint8), mode="RGB")
    td = ImageDraw.Draw(timg, "RGBA")
    for rad_px, col_rgba, w_px in (
        (246, (50, 34, 14, 225), 6),
        (222, (255, 222, 120, 225), 4),
        (196, (18, 70, 74, 200), 4),
        (148, (18, 70, 74, 210), 4),
        (117, (255, 226, 130, 225), 4),
        (86, (14, 50, 56, 230), 4),
        (64, (185, 255, 252, 235), 3),
    ):
        td.ellipse([256 - rad_px, 256 - rad_px, 256 + rad_px, 256 + rad_px], outline=col_rgba, width=w_px)

    for i in range(8):
        a = i * math.pi / 4.0 + math.pi / 8.0
        rx = 256 + math.cos(a) * 234
        ry = 256 + math.sin(a) * 234
        td.ellipse([rx - 8, ry - 8, rx + 8, ry + 8], fill=(248, 206, 102, 240), outline=(52, 34, 14, 230), width=2)

    target_p = os.path.join(HERE, "tex_paddle_target.png")
    timg.save(target_p)

    return stone_p, bronze_p, target_p


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(
    name: str,
    img_path: str,
    roughness: float = 0.86,
    metallic: float = 0.0,
    tint: tuple[float, float, float, float] = (1.0, 1.0, 1.0, 1.0),
    emit: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path, check_existing=True)
    if not tx.image.packed_file:
        tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emit > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tx.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def _clamp_uv(u: float, v: float, vmin: float = 0.02, vmax: float = 0.98) -> tuple[float, float]:
    return (u, max(vmin, min(vmax, v)))


def _face_cyl_u(face, co: Vector) -> float:
    """Continuous cylindrical U coordinate around Z avoiding +/-pi wrap stretch on single faces."""
    fc = face.calc_center_median()
    ang_c = math.atan2(fc.y, fc.x) / (2.0 * math.pi)
    ang_v = math.atan2(co.y, co.x) / (2.0 * math.pi)
    delta = ((ang_v - ang_c + 0.5) % 1.0) - 0.5
    return (ang_c + delta + 0.5) * 2.0


def _is_inner_channel_face(face, origin_offset_z: float) -> bool:
    """Return True ONLY for the waterbed floor top (z=2.80) and inner L-channel walls facing water."""
    fc = face.calc_center_median()
    wz = fc.z + origin_offset_z
    n = face.normal
    # Channel floor top at z_world = 2.80 inside channel walls
    if n.z > 0.85 and abs(wz - TROUGH_FLOOR_Z) < 0.06:
        return True
    # Inner channel wall faces (z_world in 2.80..3.50) pointing inward toward the water channel
    if wz >= TROUGH_FLOOR_Z - 0.02 and wz <= TROUGH_TOP_Z + 0.02:
        if abs(fc.x + INNER_HALF) < 0.05 and n.x > 0.8:
            return True
        if abs(fc.y + INNER_HALF) < 0.05 and n.y > 0.8:
            return True
        if abs(fc.x - INNER_HALF) < 0.05 and n.x < -0.8 and fc.y >= INNER_HALF - 0.05:
            return True
        if abs(fc.y - INNER_HALF) < 0.05 and n.y < -0.8 and fc.x >= INNER_HALF - 0.05:
            return True
    return False


def _apply_stone_uv(faces, uv_layer, origin_offset_z: float = 0.0, allow_wet: bool = False) -> None:
    """Map dry stonework to lower ashlar atlas and inner water-channel faces to wet stain atlas."""
    for f in faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        is_wet = allow_wet and _is_inner_channel_face(f, origin_offset_z)
        for lp in f.loops:
            co = lp.vert.co
            wz = co.z + origin_offset_z
            if is_wet:
                # Upper atlas half (v in 0.52 .. 0.96): dark wet waterline at bottom fading to dry stone near z=3.50
                if az >= ax and az >= ay:
                    u_val = co.x * 0.45 + 0.5
                    v_val = 0.54 + max(0.0, min(0.08, (co.y + 0.80) * 0.03))
                elif ax >= ay and ax >= az:
                    u_val = co.y * 0.45 + 0.5
                    t_z = max(0.0, min(1.0, (wz - TROUGH_FLOOR_Z) / (TROUGH_TOP_Z - TROUGH_FLOOR_Z)))
                    v_val = 0.52 + t_z * 0.44
                else:
                    u_val = co.x * 0.45 + 0.5
                    t_z = max(0.0, min(1.0, (wz - TROUGH_FLOOR_Z) / (TROUGH_TOP_Z - TROUGH_FLOOR_Z)))
                    v_val = 0.52 + t_z * 0.44
                lp[uv_layer].uv = _clamp_uv(u_val, v_val, 0.51, 0.97)
            else:
                # Lower atlas half (v in 0.03 .. 0.47): warm sunlit carved sandstone masonry
                if az >= ax and az >= ay:
                    u_val = co.x * 0.42 + 0.5
                    v_val = 0.14 + (co.y * 0.08)
                elif wz >= TROUGH_BASE_Z - 0.15:
                    # Outer trough walls & underside: clean planar UV along wall run
                    u_val = (co.y if ax >= ay else co.x) * 0.45 + 0.5
                    t_z = max(0.0, min(1.0, (wz - TROUGH_BASE_Z) / (TROUGH_TOP_Z - TROUGH_BASE_Z)))
                    v_val = 0.06 + t_z * 0.36
                else:
                    # Cylindrical pedestal & column: seamless unwrapped cylindrical U
                    u_val = _face_cyl_u(f, co)
                    t_z = max(0.0, min(1.0, wz / TROUGH_BASE_Z))
                    v_val = 0.03 + t_z * 0.43
                lp[uv_layer].uv = _clamp_uv(u_val, v_val, 0.02, 0.47)


def _apply_bronze_uv(faces, uv_layer, upper_gear: bool = False) -> None:
    vmin, vmax = (0.52, 0.97) if upper_gear else (0.03, 0.47)
    vmid = (vmin + vmax) * 0.5
    for f in faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            co = lp.vert.co
            if az >= ax and az >= ay:
                u_val = co.x * 0.8 + co.y * 0.8 + 0.5
                v_val = vmin + 0.08 if upper_gear else vmid
            else:
                u_val = _face_cyl_u(f, co)
                v_val = vmin + ((co.z * 0.75) % 0.40)
            lp[uv_layer].uv = _clamp_uv(u_val, v_val, vmin, vmax)


def add_box(
    bm,
    uv_layer,
    mat_xf: Matrix,
    size: tuple[float, float, float],
    bevel: float = 0.0,
    mat_idx: int = 0,
    uv_kind: str = "stone",
    origin_offset_z: float = 0.0,
):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    bmesh.ops.transform(bm, matrix=mat_xf @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)), verts=vs)
    faces = list({f for v in vs for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0005:
        edges = list({e for v in vs for e in v.link_edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx
            faces.append(f)
    bm.normal_update()
    all_faces = list({f for f in faces if f.is_valid})
    if uv_kind == "stone":
        _apply_stone_uv(all_faces, uv_layer, origin_offset_z=origin_offset_z, allow_wet=False)
    elif uv_kind in ("bronze_gear", "bronze_collar"):
        _apply_bronze_uv(all_faces, uv_layer, upper_gear=(uv_kind == "bronze_gear"))
    return all_faces


def add_prism(
    bm,
    uv_layer,
    z0: float,
    z1: float,
    r0: float,
    r1: float,
    segs: int = 16,
    rot_z: float = 0.0,
    mat_idx: int = 0,
    uv_kind: str = "stone",
    origin_offset_z: float = 0.0,
    bevel_ends: float = 0.0,
    center_xy: tuple[float, float] = (0.0, 0.0),
):
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=r0,
        radius2=r1,
        depth=(z1 - z0),
    )
    vs = ret["verts"]
    xf = Matrix.Translation((center_xy[0], center_xy[1], (z0 + z1) * 0.5)) @ Matrix.Rotation(rot_z, 4, "Z")
    bmesh.ops.transform(bm, matrix=xf, verts=vs)
    faces = list({f for v in vs for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    if bevel_ends > 0.0005:
        cap_edges = [
            e for v in vs for e in v.link_edges
            if len(e.link_faces) == 2 and abs(e.link_faces[0].normal.z - e.link_faces[1].normal.z) > 0.4
        ]
        if cap_edges:
            bev = bmesh.ops.bevel(bm, geom=list(set(cap_edges)), offset=bevel_ends, segments=1, affect="EDGES")
            for f in bev.get("faces", []):
                f.material_index = mat_idx
                faces.append(f)
    bm.normal_update()
    all_faces = list({f for f in faces if f.is_valid})
    if uv_kind == "stone":
        _apply_stone_uv(all_faces, uv_layer, origin_offset_z=origin_offset_z, allow_wet=False)
    elif uv_kind in ("bronze_gear", "bronze_collar"):
        _apply_bronze_uv(all_faces, uv_layer, upper_gear=(uv_kind == "bronze_gear"))
    return all_faces


def add_extruded_poly(
    bm,
    uv_layer,
    pts_xy: list[tuple[float, float]],
    z0: float,
    z1: float,
    mat_idx: int = 0,
    origin_offset_z: float = 0.0,
    allow_wet: bool = True,
):
    """Extrude a closed XY polygon from z0 to z1 with clean flat cap faces."""
    bot_verts = [bm.verts.new((x, y, z0)) for x, y in pts_xy]
    top_verts = [bm.verts.new((x, y, z1)) for x, y in pts_xy]
    faces = []
    n = len(pts_xy)
    for i in range(n):
        ni = (i + 1) % n
        faces.append(bm.faces.new((bot_verts[i], bot_verts[ni], top_verts[ni], top_verts[i])))
    faces.append(bm.faces.new(list(reversed(bot_verts))))
    faces.append(bm.faces.new(top_verts))
    for f in faces:
        f.material_index = mat_idx
    bm.normal_update()
    _apply_stone_uv(faces, uv_layer, origin_offset_z=origin_offset_z, allow_wet=allow_wet)
    return faces


def finalize_mesh(bm, name: str, materials: list) -> bpy.types.Mesh:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    for f in bm.faces:
        f.smooth = False
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = False
    for mat in materials:
        mesh.materials.append(mat)
    return mesh


def build_pedestal_base(materials: list) -> bpy.types.Object:
    """Stationary stepped octagonal/cylindrical sandstone base & bronze bearing collar (z = 0.00..1.45m)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    oct_rot = math.pi / 8.0

    # 1. Ground footing octagonal plinth (min_z = 0.000m, outer radius = 1.10m)
    add_prism(bm, uv, 0.00, 0.24, 1.10, 1.07, segs=8, rot_z=oct_rot, mat_idx=0, uv_kind="stone", bevel_ends=0.025)

    # 4 diagonal carved corner buttress blocks anchoring the octagon
    for k in range(4):
        ang = (k + 0.5) * math.pi * 0.5
        xf = Matrix.Translation((math.cos(ang) * 0.86, math.sin(ang) * 0.86, 0.21)) @ Matrix.Rotation(ang, 4, "Z")
        add_box(bm, uv, xf, (0.44, 0.34, 0.42), bevel=0.025, mat_idx=0, uv_kind="stone")

    # 2. Stepped mid plinth + recessed groove molding
    add_prism(bm, uv, 0.23, 0.54, 0.96, 0.89, segs=8, rot_z=oct_rot, mat_idx=0, uv_kind="stone", bevel_ends=0.02)
    add_prism(bm, uv, 0.53, 0.64, 0.84, 0.80, segs=16, mat_idx=0, uv_kind="stone")

    # 3. Stationary carved cylindrical/16-sided pedestal column (z = 0.63..1.30m) + 8 vertical pilasters
    add_prism(bm, uv, 0.63, 1.30, 0.76, 0.73, segs=16, mat_idx=0, uv_kind="stone")
    for k in range(8):
        ang = k * math.pi * 0.25
        xf = Matrix.Translation((math.cos(ang) * 0.73, math.sin(ang) * 0.73, 0.96)) @ Matrix.Rotation(ang, 4, "Z")
        add_box(bm, uv, xf, (0.14, 0.20, 0.62), bevel=0.015, mat_idx=0, uv_kind="stone")

    # 4. Upper stone capital & stationary antique bronze bearing collar at z = 1.45m
    add_prism(bm, uv, 1.28, 1.38, 0.74, 0.83, segs=16, mat_idx=0, uv_kind="stone", bevel_ends=0.012)
    add_prism(bm, uv, 1.37, COLLAR_Z, 0.83, 0.80, segs=16, mat_idx=1, uv_kind="bronze_collar", bevel_ends=0.01)

    for k in range(12):
        ang = (k + 0.5) * (2.0 * math.pi / 12.0)
        xf = Matrix.Translation((math.cos(ang) * 0.815, math.sin(ang) * 0.815, 1.41)) @ Matrix.Rotation(ang, 4, "Z")
        add_box(bm, uv, xf, (0.045, 0.055, 0.045), bevel=0.008, mat_idx=1, uv_kind="bronze_collar")

    mesh = finalize_mesh(bm, "PedestalBase_mesh", materials)
    return bpy.data.objects.new("PedestalBase", mesh)


def _add_target_paddle(bm, uv_layer, side_sign: float, arm_end_x: float) -> None:
    """Build horizontal lever beam, bronze clamp yoke, and double-sided gun target paddle on one side."""
    oz = COLLAR_Z
    arm_z_local = 2.25 - oz  # world 2.25m (spanning 2.15..2.35m)

    # 1. Horizontal lever arm extending from column surface (0.68) out to ±1.65m
    arm_start_x = 0.66
    arm_mid_x = side_sign * (arm_start_x + arm_end_x) * 0.5
    arm_len = arm_end_x - arm_start_x
    add_box(
        bm,
        uv_layer,
        Matrix.Translation((arm_mid_x, 0.0, arm_z_local)),
        (arm_len, 0.16, 0.18),
        bevel=0.015,
        mat_idx=1,
        uv_kind="bronze_collar",
        origin_offset_z=oz,
    )
    for bx in (0.96, 1.32, 1.56):
        add_box(
            bm,
            uv_layer,
            Matrix.Translation((side_sign * bx, 0.0, arm_z_local)),
            (0.08, 0.20, 0.22),
            bevel=0.01,
            mat_idx=1,
            uv_kind="bronze_collar",
            origin_offset_z=oz,
        )

    # 2. Stepped bronze bracket yoke connecting arm tip (±1.65) to paddle center (±1.92, z_world = 2.05)
    #    Keeping paddle top (2.05 + 0.47 = 2.52m) strictly below trough underside (2.55m)!
    pad_cx = side_sign * 1.92
    pad_cz_local = 2.05 - oz
    yoke_xf = (
        Matrix.Translation((side_sign * 1.70, 0.0, (arm_z_local + pad_cz_local) * 0.5))
        @ Matrix.Rotation(side_sign * 0.40, 4, "Y")
    )
    add_box(bm, uv_layer, yoke_xf, (0.44, 0.14, 0.14), bevel=0.012, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz)

    # 3. Circular/12-sided Gun Target Paddle housing (diameter ~0.94m, facing +Y and -Y Blender)
    rot_y_face = Matrix.Rotation(math.pi * 0.5, 4, "X")
    pad_xf = Matrix.Translation((pad_cx, 0.0, pad_cz_local)) @ rot_y_face
    segs = 12
    ret_bezel = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=0.47, radius2=0.47, depth=0.17)
    bmesh.ops.transform(bm, matrix=pad_xf, verts=ret_bezel["verts"])
    bezel_faces = list({f for v in ret_bezel["verts"] for f in v.link_faces})
    for f in bezel_faces:
        f.material_index = 1
    bezel_edges = [
        e for v in ret_bezel["verts"] for e in v.link_edges
        if len(e.link_faces) == 2 and abs(e.link_faces[0].normal.y - e.link_faces[1].normal.y) > 0.35
    ]
    if bezel_edges:
        bev = bmesh.ops.bevel(bm, geom=list(set(bezel_edges)), offset=0.025, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = 1
            bezel_faces.append(f)
    bm.normal_update()
    _apply_bronze_uv(list({f for f in bezel_faces if f.is_valid}), uv_layer, upper_gear=False)

    # 4 cardinal bronze rim tabs (staying <= z_world 2.53m so zero trough collision)
    for ang_deg in (0, 90, 180, 270):
        ar = math.radians(ang_deg)
        tx = pad_cx + math.cos(ar) * 0.445
        tz = pad_cz_local + math.sin(ar) * 0.445
        tab_xf = Matrix.Translation((tx, 0.0, tz)) @ Matrix.Rotation(-ar, 4, "Y")
        add_box(bm, uv_layer, tab_xf, (0.08, 0.21, 0.11), bevel=0.01, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz)

    # Double-sided glowing target emblem faces (r = 0.405m) on +Y and -Y sides
    for y_dir in (-1.0, 1.0):
        ret_disc = bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            cap_tris=False,
            segments=16,
            radius1=0.405,
            radius2=0.405,
            depth=0.028,
        )
        disc_xf = Matrix.Translation((pad_cx, y_dir * 0.086, pad_cz_local)) @ rot_y_face
        bmesh.ops.transform(bm, matrix=disc_xf, verts=ret_disc["verts"])
        disc_faces = list({f for v in ret_disc["verts"] for f in v.link_faces})
        bm.normal_update()
        for f in disc_faces:
            f.material_index = 2
            for lp in f.loops:
                co = lp.vert.co
                u_t = (co.x - pad_cx) / 0.83 + 0.5
                v_t = (co.z - pad_cz_local) / 0.83 + 0.5
                lp[uv_layer].uv = (max(0.01, min(0.99, u_t)), max(0.01, min(0.99, v_t)))

        ret_boss = bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            cap_tris=False,
            segments=12,
            radius1=0.105,
            radius2=0.082,
            depth=0.032,
        )
        boss_rot = Matrix.Rotation(math.pi * 0.5 if y_dir < 0 else -math.pi * 0.5, 4, "X")
        boss_xf = Matrix.Translation((pad_cx, y_dir * 0.104, pad_cz_local)) @ boss_rot
        bmesh.ops.transform(bm, matrix=boss_xf, verts=ret_boss["verts"])
        boss_faces = list({f for v in ret_boss["verts"] for f in v.link_faces})
        bm.normal_update()
        for f in boss_faces:
            f.material_index = 2
            for lp in f.loops:
                co = lp.vert.co
                u_t = (co.x - pad_cx) / 0.83 + 0.5
                v_t = (co.z - pad_cz_local) / 0.83 + 0.5
                lp[uv_layer].uv = (max(0.01, min(0.99, u_t)), max(0.01, min(0.99, v_t)))


def _add_l_bend_trough(bm, uv_layer) -> None:
    """
    Build top 90° L-bend stone trough (world z = 2.55..3.50m) & decorative bronze corner arch (3.50..3.80m):
    - Floor top = 2.80m, inner clear width = 1.00m, outer width = 1.60m, walls up to 3.50m
    - Arm A runs along +Y Blender (-Z Godot) to y = +1.80m (open end)
    - Arm B runs along +X Blender (+X Godot) to x = +1.80m (open end)
    - Outer -X and -Y walls seal the L-corner completely; inner corner (+0.50, +0.50) has clean 90° passage.
    """
    oz = COLLAR_Z
    z_bot = TROUGH_BASE_Z - oz    # 1.10
    z_bed = TROUGH_FLOOR_Z - oz   # 1.35
    z_top = TROUGH_TOP_Z - oz     # 2.05

    # 1. Seamless L-shaped trough floor slab (world z = 2.55 .. 2.80m)
    l_floor_pts = [
        (-OUTER_HALF, -OUTER_HALF),
        (ARM_END, -OUTER_HALF),
        (ARM_END, OUTER_HALF),
        (OUTER_HALF, OUTER_HALF),
        (OUTER_HALF, ARM_END),
        (-OUTER_HALF, ARM_END),
    ]
    add_extruded_poly(bm, uv_layer, l_floor_pts, z_bot, z_bed, mat_idx=0, origin_offset_z=oz, allow_wet=True)

    # 2. Continuous L-shaped Outer Back Wall (sealing -X and -Y sides completely, world z = 2.80..3.50m)
    outer_wall_pts = [
        (-OUTER_HALF, -OUTER_HALF),
        (ARM_END, -OUTER_HALF),
        (ARM_END, -INNER_HALF),
        (-INNER_HALF, -INNER_HALF),
        (-INNER_HALF, ARM_END),
        (-OUTER_HALF, ARM_END),
    ]
    add_extruded_poly(bm, uv_layer, outer_wall_pts, z_bed, z_top, mat_idx=0, origin_offset_z=oz, allow_wet=True)

    # 3. Continuous L-shaped Inner Corner Wall (Arm A +X side & Arm B +Y side, world z = 2.80..3.50m)
    inner_wall_pts = [
        (INNER_HALF, INNER_HALF),
        (ARM_END, INNER_HALF),
        (ARM_END, OUTER_HALF),
        (OUTER_HALF, OUTER_HALF),
        (OUTER_HALF, ARM_END),
        (INNER_HALF, ARM_END),
    ]
    add_extruded_poly(bm, uv_layer, inner_wall_pts, z_bed, z_top, mat_idx=0, origin_offset_z=oz, allow_wet=True)

    # 4. Sandstone corbel supports underneath trough (properly angled up toward overhanging arm!)
    add_prism(
        bm,
        uv_layer,
        2.42 - oz,
        z_bot,
        0.72,
        0.88,
        segs=8,
        rot_z=math.pi / 8.0,
        mat_idx=0,
        uv_kind="stone",
        origin_offset_z=oz,
    )
    # Clean two-tier stepped stone corbel bracket under Arm A (+Y only, clear of X paddles & flush against trough underside)
    add_box(
        bm,
        uv_layer,
        Matrix.Translation((0.0, 1.06, 2.48 - oz)),
        (0.56, 0.84, 0.14),
        bevel=0.015,
        mat_idx=0,
        uv_kind="stone",
        origin_offset_z=oz,
    )
    add_box(
        bm,
        uv_layer,
        Matrix.Translation((0.0, 0.90, 2.34 - oz)),
        (0.46, 0.54, 0.14),
        bevel=0.015,
        mat_idx=0,
        uv_kind="stone",
        origin_offset_z=oz,
    )
    # Rear -X / -Y stone corner pilasters tucked under closed corner
    for bx, by, rz in ((-0.70, 0.0, 0.0), (0.0, -0.70, math.pi * 0.5)):
        add_box(
            bm,
            uv_layer,
            Matrix.Translation((bx, by, 2.45 - oz)) @ Matrix.Rotation(rz, 4, "Z"),
            (0.22, 0.56, 0.20),
            bevel=0.015,
            mat_idx=0,
            uv_kind="stone",
            origin_offset_z=oz,
        )

    # 5. Top Decorative Antique Bronze Corner Brace & Arch (world z = 3.50..3.80m)
    #    a) Outer corner vertical bronze clamp guard (external corner only)
    add_box(
        bm,
        uv_layer,
        Matrix.Translation((-0.74, -0.74, 3.04 - oz)) @ Matrix.Rotation(math.pi * 0.25, 4, "Z"),
        (0.22, 0.22, 1.02),
        bevel=0.015,
        mat_idx=1,
        uv_kind="bronze_collar",
        origin_offset_z=oz,
    )
    #    b) Bronze saddle caps gripping the top of the outer corner walls (-X / -Y) and inner corner (+0.65, +0.65)
    add_box(bm, uv_layer, Matrix.Translation((-0.65, -0.25, 3.525 - oz)), (0.34, 1.14, 0.07), bevel=0.01, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz)
    add_box(bm, uv_layer, Matrix.Translation((-0.25, -0.65, 3.525 - oz)), (1.14, 0.34, 0.07), bevel=0.01, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz)
    add_box(bm, uv_layer, Matrix.Translation((0.65, 0.65, 3.525 - oz)), (0.34, 0.34, 0.07), bevel=0.01, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz)

    #    c) Two exterior bronze U-strap bands clamping Arm A (y=1.32) & Arm B (x=1.32) - channel stays 100% open!
    for x_pos, y_pos, rot_arm in ((0.0, 1.32, 0.0), (1.32, 0.0, -math.pi * 0.5)):
        xf_u = Matrix.Translation((x_pos, y_pos, 0.0)) @ Matrix.Rotation(rot_arm, 4, "Z")
        for sx in (-0.815, 0.815):
            add_box(bm, uv_layer, xf_u @ Matrix.Translation((sx, 0.0, 3.04 - oz)), (0.055, 0.14, 0.96), bevel=0.008, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz)
            add_box(bm, uv_layer, xf_u @ Matrix.Translation((sx * 0.80, 0.0, 3.52 - oz)), (0.34, 0.14, 0.06), bevel=0.008, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz)

    #    d) Diagonal Antique Bronze Arch spanning across the 90° bend from (-0.65, -0.65) to (+0.65, +0.65),
    #       arching strictly above z = 3.50m up to z = 3.80m!
    diag_rot = Matrix.Rotation(math.pi * 0.25, 4, "Z")
    span_half = math.hypot(0.65, 0.65)
    n_arch = 7
    for i in range(n_arch):
        t0 = -1.0 + 2.0 * i / n_arch
        t1 = -1.0 + 2.0 * (i + 1) / n_arch
        s0, s1 = t0 * span_half, t1 * span_half
        z0_w = 3.53 + 0.20 * (1.0 - t0 * t0)
        z1_w = 3.53 + 0.20 * (1.0 - t1 * t1)
        zm_l = 0.5 * (z0_w + z1_w) - oz
        seg_len = math.hypot(s1 - s0, z1_w - z0_w) + 0.025
        pitch = math.atan2(z1_w - z0_w, s1 - s0)
        xf_seg = diag_rot @ Matrix.Translation((0.5 * (s0 + s1), 0.0, zm_l)) @ Matrix.Rotation(-pitch, 4, "Y")
        add_box(bm, uv_layer, xf_seg, (seg_len, 0.14, 0.095), bevel=0.012, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz)

    # Finial crest crowning the arch at exactly world z = 3.80m
    add_prism(bm, uv_layer, 3.70 - oz, 3.80 - oz, 0.13, 0.04, segs=8, rot_z=math.pi / 8.0, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz)


def build_rotatable_head(materials: list) -> bpy.types.Object:
    """Upper rotating column + paddles + 90° L-trough + top bronze arch (origin at world z = 1.45m)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    oz = COLLAR_Z

    # 1. Rotating bronze base flange seated flush on PedestalBase collar at z_world = 1.45m (local z = 0.00m)
    add_prism(bm, uv, 0.00, 0.10, 0.76, 0.72, segs=16, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz, bevel_ends=0.01)

    # 2. Central cylindrical sandstone column (r = 0.68m, z_world = 1.54..2.55m -> local 0.09..1.10m)
    add_prism(bm, uv, 0.09, TROUGH_BASE_Z - oz, 0.68, 0.68, segs=16, mat_idx=0, uv_kind="stone", origin_offset_z=oz)

    for k in range(8):
        ang = k * math.pi * 0.25
        xf = Matrix.Translation((math.cos(ang) * 0.68, math.sin(ang) * 0.68, 1.79 - oz)) @ Matrix.Rotation(ang, 4, "Z")
        add_box(bm, uv, xf, (0.09, 0.15, 0.44), bevel=0.01, mat_idx=0, uv_kind="stone", origin_offset_z=oz)

    add_prism(bm, uv, 2.45 - oz, TROUGH_BASE_Z - oz, 0.68, 0.77, segs=16, mat_idx=0, uv_kind="stone", origin_offset_z=oz)

    # 3. Two Horizontal Lever Paddle Arms + Double-Sided Gun Target Paddles along ±X
    _add_target_paddle(bm, uv, side_sign=-1.0, arm_end_x=1.65)
    _add_target_paddle(bm, uv, side_sign=+1.0, arm_end_x=1.65)

    # 4. Top 90° L-Bend Stone Trough & Bronze Arch
    _add_l_bend_trough(bm, uv)

    mesh = finalize_mesh(bm, "RotatableHead_mesh", materials)
    obj = bpy.data.objects.new("RotatableHead", mesh)
    obj.location = (0.0, 0.0, COLLAR_Z)
    return obj


def build_bronze_gear(materials: list, parent_obj: bpy.types.Object) -> bpy.types.Object:
    """Prominent 12-tooth antique bronze gear ring wrapping column at z_world = 2.05..2.45m."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    oz = COLLAR_Z

    z0 = 2.05 - oz  # 0.60
    z1 = 2.45 - oz  # 1.00

    add_prism(bm, uv, z0, z1, 0.77, 0.77, segs=24, mat_idx=1, uv_kind="bronze_gear", origin_offset_z=oz)
    add_prism(bm, uv, z0, z0 + 0.06, 0.82, 0.80, segs=24, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz, bevel_ends=0.008)
    add_prism(bm, uv, z1 - 0.06, z1, 0.80, 0.82, segs=24, mat_idx=1, uv_kind="bronze_collar", origin_offset_z=oz, bevel_ends=0.008)

    n_teeth = 12
    for i in range(n_teeth):
        ang = (i + 0.5) * (2.0 * math.pi / n_teeth)
        xf_tooth = Matrix.Translation((math.cos(ang) * 0.83, math.sin(ang) * 0.83, 0.5 * (z0 + z1))) @ Matrix.Rotation(ang, 4, "Z")
        add_box(bm, uv, xf_tooth, (0.17, 0.16, 0.28), bevel=0.022, mat_idx=1, uv_kind="bronze_gear", origin_offset_z=oz)
        xf_tip = Matrix.Translation((math.cos(ang) * 0.90, math.sin(ang) * 0.90, 0.5 * (z0 + z1))) @ Matrix.Rotation(ang, 4, "Z")
        add_box(bm, uv, xf_tip, (0.07, 0.10, 0.24), bevel=0.015, mat_idx=1, uv_kind="bronze_gear", origin_offset_z=oz)

    for sx in (-1.0, 1.0):
        add_box(
            bm,
            uv,
            Matrix.Translation((sx * 0.78, 0.0, 2.25 - oz)),
            (0.24, 0.28, 0.29),
            bevel=0.018,
            mat_idx=1,
            uv_kind="bronze_collar",
            origin_offset_z=oz,
        )

    mesh = finalize_mesh(bm, "BronzeGear_mesh", materials)
    obj = bpy.data.objects.new("BronzeGear", mesh)
    obj.parent = parent_obj
    obj.location = (0.0, 0.0, 0.0)
    return obj


def build_model() -> None:
    if HAS_PIL:
        stone_p, bronze_p, target_p = generate_textures()
    else:
        subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
        stone_p = os.path.join(HERE, "tex_rot_pillar_stone.png")
        bronze_p = os.path.join(HERE, "tex_rot_bronze_gear.png")
        target_p = os.path.join(HERE, "tex_paddle_target.png")

    clear_scene()
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_rot_pillar_stone", stone_p, roughness=0.88, metallic=0.0, tint=(0.86, 0.70, 0.48, 1.0))
    mat_bronze = make_mat("mat_rot_bronze_gear", bronze_p, roughness=0.38, metallic=0.72, tint=(0.56, 0.39, 0.18, 1.0))
    mat_target = make_mat("mat_paddle_target", target_p, roughness=0.32, metallic=0.10, tint=(0.18, 0.88, 0.86, 1.0), emit=0.52)
    materials = [mat_stone, mat_bronze, mat_target]

    pedestal_obj = build_pedestal_base(materials)
    col.objects.link(pedestal_obj)

    head_obj = build_rotatable_head(materials)
    col.objects.link(head_obj)

    gear_obj = build_bronze_gear(materials, head_obj)
    col.objects.link(gear_obj)

    blend_path = os.path.join(HERE, "aqueduct_rotatable_trough.blend")
    glb_path = os.path.join(HERE, "aqueduct_rotatable_trough.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print("DONE aqueduct_rotatable_trough ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
