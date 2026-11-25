"""
Tạo asset 3D: Wind Flame Brazier (Đài Lửa Dẫn Gió — Fan wind-flame puzzle pedestal)
Thư mục nguồn: assets/models/desert/wind_flame_brazier/
Đầu ra:
  - tex_brazier_sandstone.png (512x512 weathered carved sandstone with glowing warm orange-gold rune band)
  - tex_brazier_bronze.png (512x512 dark aged desert bronze with turquoise verdigris patina & engraved bevels)
  - tex_brazier_ember_flame.png (512x512 glowing ember bed + multi-tone flame gradient yellow/orange/red)
  - wind_flame_brazier.blend, wind_flame_brazier.glb
Cấu trúc node trong .glb:
  - BrazierBody (bệ bát giác bậc thang, trụ soi rãnh, 4 thanh chống uốn cong, chậu đồng lớn có 2 cánh gió & vòi hướng +Y, lớp than hồng)
  - FlameCore   (cụm lưỡi lửa xoáy faceted tách riêng từ z=1.65m..2.35m để Godot bật/tắt trạng thái cháy)
Quy ước kích thước: ~1.85m (X rộng) x ~1.85m (Y Blender / Z Godot sâu) x ~2.35m (Z Blender / Y Godot cao), min_z = 0.0, mặt trước +Y Blender (-Z Godot).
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

    # -------------------------------------------------------------------------
    # 1. tex_brazier_sandstone.png (512x512):
    #    - v_up [0.00..0.72]: weathered carved desert sandstone + flute shading
    #    - v_up [0.72..1.00]: carved dark stone frieze with glowing warm orange-gold rune band
    # -------------------------------------------------------------------------
    sn1 = _noise_grid(S, S, 28, 901)
    sn2 = _noise_grid(S, S, 7, 902)
    sn3 = _noise_grid(S, S, 3, 903)

    strata = np.sin(v_up * 26.0 * math.pi + sn1 * 2.8) * 0.045
    flute_shade = np.cos(u * 8.0 * math.pi) * 0.055
    grain = (sn1 - 0.5) * 0.14 + (sn2 - 0.5) * 0.09 + (sn3 - 0.5) * 0.05
    pitting = np.where(sn3 < 0.14, -0.10, 0.0)

    sand_val = np.clip(0.96 + strata + flute_shade + grain + pitting, 0.58, 1.24)
    # Dust/sand-scoured grounding patina near very bottom (v_up < 0.13)
    base_dust = np.clip((0.13 - v_up) / 0.13, 0.0, 1.0) * 0.24

    sarr = np.zeros((S, S, 3), dtype=np.float32)
    sarr[..., 0] = 0.80 * sand_val * (1.0 - base_dust * 0.55) + 0.58 * base_dust
    sarr[..., 1] = 0.62 * sand_val * (1.0 - base_dust * 0.58) + 0.44 * base_dust
    sarr[..., 2] = 0.39 * sand_val * (1.0 - base_dust * 0.62) + 0.28 * base_dust

    # Dark recessed rune frieze band (v_up in [0.72..1.00] -> image y in [0..143])
    rune_band = (v_up >= 0.72) & (v_up <= 1.00)
    dark_stone_val = np.clip(0.88 + (sn2 - 0.5) * 0.16, 0.65, 1.12)
    sarr[..., 0] = np.where(rune_band, 0.34 * dark_stone_val, sarr[..., 0])
    sarr[..., 1] = np.where(rune_band, 0.22 * dark_stone_val, sarr[..., 1])
    sarr[..., 2] = np.where(rune_band, 0.13 * dark_stone_val, sarr[..., 2])

    simg = Image.fromarray(np.clip(sarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(simg, "RGBA")

    # Carved sandstone block joints & bevel highlights in lower zone (y in 144..511)
    for jy in (224, 336, 438):
        sd.line([(0, jy), (S, jy)], fill=(72, 46, 24, 185), width=4)
        sd.line([(0, jy + 4), (S, jy + 4)], fill=(246, 212, 152, 130), width=2)
    for fx in range(32, S, 64):
        sd.line([(fx, 160), (fx, 430)], fill=(90, 58, 30, 80), width=3)
        sd.line([(fx + 4, 160), (fx + 4, 430)], fill=(242, 204, 144, 70), width=2)

    # Border frames for rune band (image y = 0..143 corresponds to v_up = 1.00..0.72)
    sd.rectangle([0, 0, S, 18], fill=(168, 124, 72, 240))
    sd.rectangle([0, 124, S, 144], fill=(168, 124, 72, 240))
    sd.line([(0, 18), (S, 18)], fill=(54, 32, 16, 220), width=4)
    sd.line([(0, 124), (S, 124)], fill=(245, 202, 136, 175), width=3)

    # Glowing warm orange-gold wind-flame runes across the band (y center ~ 71)
    glow_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow_layer, "RGBA")
    core_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cd = ImageDraw.Draw(core_layer, "RGBA")

    for k in range(8):
        cx = k * 64 + 32
        cy = 71
        # Diamond solar-wind glyph + flanking wind chevrons
        pts_diamond = [(cx, cy - 28), (cx + 18, cy), (cx, cy + 28), (cx - 18, cy)]
        pts_left = [(cx - 28, cy - 18), (cx - 16, cy), (cx - 28, cy + 18)]
        pts_right = [(cx + 28, cy - 18), (cx + 16, cy), (cx + 28, cy + 18)]
        pts_inner = [(cx, cy - 12), (cx + 8, cy), (cx, cy + 12), (cx - 8, cy)]

        for drawer, col_line, col_fill, w_main in (
            (gd, (255, 138, 24, 245), (255, 148, 28, 165), 14),
            (cd, (255, 236, 128, 255), (255, 248, 195, 255), 5),
        ):
            drawer.polygon(pts_diamond, outline=col_line, width=w_main)
            drawer.polygon(pts_inner, fill=col_fill)
            drawer.line(pts_left, fill=col_line, width=max(4, w_main - 2), joint="curve")
            drawer.line(pts_right, fill=col_line, width=max(4, w_main - 2), joint="curve")

    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(radius=4.5))
    simg_rgba = simg.convert("RGBA")
    simg_rgba = Image.alpha_composite(simg_rgba, glow_layer)
    simg_rgba = Image.alpha_composite(simg_rgba, core_layer)
    sand_p = os.path.join(HERE, "tex_brazier_sandstone.png")
    simg_rgba.convert("RGB").save(sand_p)

    # -------------------------------------------------------------------------
    # 2. tex_brazier_bronze.png (512x512):
    #    - Dark aged desert bronze with turquoise verdigris patina & engraved bevels
    #    - v_up [0.00..0.50]: hammered aged bronze body + verdigris in recesses
    #    - v_up [0.50..1.00]: chased bronze rim & wind-vane chevron filigree
    # -------------------------------------------------------------------------
    bn1 = _noise_grid(S, S, 24, 911)
    bn2 = _noise_grid(S, S, 6, 912)
    bn3 = _noise_grid(S, S, 3, 913)

    hammer = np.clip(0.95 + (bn1 - 0.5) * 0.24 + (bn2 - 0.5) * 0.14 + (bn3 - 0.5) * 0.06, 0.58, 1.25)
    seam_prox = np.exp(-((v_up - 0.25) / 0.055) ** 2) + np.exp(-((v_up - 0.52) / 0.045) ** 2) + np.exp(-((v_up - 0.88) / 0.05) ** 2)
    patina_mask = np.clip((bn1 - 0.48) * 1.9 + seam_prox * 0.55 + (bn2 - 0.5) * 0.45, 0.0, 0.72)

    bronze_r = 0.42 * hammer
    bronze_g = 0.29 * hammer
    bronze_b = 0.16 * hammer

    verdigris_r = 0.20 + (bn2 - 0.5) * 0.08
    verdigris_g = 0.64 + (bn2 - 0.5) * 0.12
    verdigris_b = 0.58 + (bn2 - 0.5) * 0.10

    barr = np.zeros((S, S, 3), dtype=np.float32)
    barr[..., 0] = bronze_r * (1.0 - patina_mask) + verdigris_r * patina_mask
    barr[..., 1] = bronze_g * (1.0 - patina_mask) + verdigris_g * patina_mask
    barr[..., 2] = bronze_b * (1.0 - patina_mask) + verdigris_b * patina_mask

    bimg = Image.fromarray(np.clip(barr * 255, 0, 255).astype(np.uint8), mode="RGB")
    bd = ImageDraw.Draw(bimg, "RGBA")

    # Engraved bevel bands & rivets (lower bowl + upper wing/rim bands)
    for by in (64, 176, 256, 384, 464):
        bd.rectangle([0, by - 11, S, by + 11], fill=(168, 122, 62, 145))
        bd.line([(0, by - 11), (S, by - 11)], fill=(38, 25, 14, 225), width=3)
        bd.line([(0, by + 11), (S, by + 11)], fill=(230, 184, 108, 180), width=3)
        for rx in range(32, S, 64):
            bd.ellipse([rx - 7, by - 7, rx + 7, by + 7], fill=(214, 166, 86, 235), outline=(44, 28, 16, 225), width=2)

    # Engraved wind-chevron & verdigris inlay motif on upper half (image y in 16..240 -> v_up 0.53..0.97)
    for kx in range(32, S, 64):
        # Upper wing feather grooves
        bd.line([(kx - 22, 128), (kx, 88), (kx + 22, 128)], fill=(42, 28, 16, 220), width=5)
        bd.line([(kx - 22, 132), (kx, 92), (kx + 22, 132)], fill=(224, 178, 98, 195), width=2)
        bd.line([(kx - 14, 152), (kx, 124), (kx + 14, 152)], fill=(78, 196, 178, 190), width=4)

    bronze_p = os.path.join(HERE, "tex_brazier_bronze.png")
    bimg.save(bronze_p)

    # -------------------------------------------------------------------------
    # 3. tex_brazier_ember_flame.png (512x512):
    #    - v_up [0.00..0.46]: glowing ember ash bed (dark cracked charcoal + molten orange/yellow coals)
    #    - v_up [0.50..1.00]: multi-tone flame gradient (incandescent yellow -> blazing orange -> fiery red tip)
    # -------------------------------------------------------------------------
    en1 = _noise_grid(S, S, 16, 921)
    en2 = _noise_grid(S, S, 5, 922)
    en3 = _noise_grid(S, S, 3, 923)

    # Cracked ember bed: bright glowing fissures where crack_val is high, dark ash crust elsewhere
    crack_field = np.abs(en1 - 0.5) * 2.0 + (en2 - 0.5) * 0.35
    glow_crack = np.clip((0.28 - crack_field) / 0.22, 0.0, 1.0) ** 1.35
    hot_coal = np.clip((en2 - 0.66) * 3.0, 0.0, 1.0) * 0.85
    ember_heat = np.clip(np.maximum(glow_crack, hot_coal) + (0.5 - np.abs(u - 0.5)) * 0.16, 0.0, 1.0)

    # Dark ash RGB (0.14, 0.09, 0.08) -> glowing orange-gold (1.0, 0.45, 0.06) -> white-yellow core (1.0, 0.88, 0.42)
    ash_var = 0.85 + (en3 - 0.5) * 0.30
    er = np.clip(0.15 * ash_var + ember_heat * 0.90, 0.0, 1.0)
    eg = np.clip(0.10 * ash_var + (ember_heat ** 1.25) * 0.56 + (ember_heat ** 3.0) * 0.30, 0.0, 1.0)
    eb = np.clip(0.09 * ash_var + (ember_heat ** 2.6) * 0.34, 0.0, 1.0)

    # Flame gradient in upper half (v_up in [0.50..1.00]): t_f = 0 at flame base -> 1 at flame tip
    t_raw = np.clip((v_up - 0.50) / 0.50, 0.0, 1.0)
    flame_wave = np.sin(u * 12.0 * math.pi + en1 * 3.2) * 0.07 + (en2 - 0.5) * 0.12
    t_f = np.clip(t_raw + flame_wave * (0.35 + 0.65 * t_raw), 0.0, 1.0)

    # Smooth multi-tone flame gradient (radiant yellow-gold base -> blazing orange -> bright flame red-orange tip)
    fr = np.clip(1.0 - np.maximum(0.0, t_f - 0.80) * 0.35, 0.88, 1.0)
    fg = np.clip(0.96 * (1.0 - t_f * 0.85) ** 1.05 + 0.14, 0.16, 0.99)
    fb = np.clip(0.68 * np.maximum(0.0, 1.0 - t_f * 2.1) ** 1.45 + 0.04, 0.04, 0.74)

    farr = np.zeros((S, S, 3), dtype=np.float32)
    flame_half = v_up >= 0.48
    farr[..., 0] = np.where(flame_half, fr, er)
    farr[..., 1] = np.where(flame_half, fg, eg)
    farr[..., 2] = np.where(flame_half, fb, eb)

    flame_p = os.path.join(HERE, "tex_brazier_ember_flame.png")
    Image.fromarray(np.clip(farr * 255, 0, 255).astype(np.uint8), mode="RGB").save(flame_p)

    return sand_p, bronze_p, flame_p


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(
    name: str,
    img_path: str,
    roughness: float = 0.86,
    tint: tuple[float, float, float, float] = (1.0, 1.0, 1.0, 1.0),
    metallic: float = 0.0,
    emit_strength: float = 0.0,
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
    if emit_strength > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tx.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def _clamp_uv(u: float, v: float, vmin: float = 0.02, vmax: float = 0.98) -> tuple[float, float]:
    return (u, max(vmin, min(vmax, v)))


def _add_oct_frustum(
    bm,
    uv_layer,
    z_rings: list[tuple[float, float]],
    mat_indices: list[int],
    uv_v_ranges: list[tuple[float, float]],
    segs: int = 8,
    rot_offset: float = math.pi / 8.0,
    cap_bottom: bool = True,
    cap_top: bool = True,
) -> None:
    """Create a multi-ring octagonal/polygonal prism stack with clean cylindrical & planar UVs."""
    rings = []
    angles = [rot_offset + 2.0 * math.pi * i / segs for i in range(segs)]
    for z, r in z_rings:
        ring = [bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for a in angles]
        rings.append(ring)

    for k in range(len(rings) - 1):
        r0 = rings[k]
        r1 = rings[k + 1]
        mat_i = mat_indices[k]
        v0, v1 = uv_v_ranges[k]
        for i in range(segs):
            ni = (i + 1) % segs
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            f.material_index = mat_i
            u0 = (i / segs) * 2.0
            u1 = ((i + 1) / segs) * 2.0
            uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
            for lp, uv_val in zip(f.loops, uvs):
                lp[uv_layer].uv = uv_val

    if cap_bottom:
        f_bot = bm.faces.new(list(reversed(rings[0])))
        f_bot.material_index = mat_indices[0]
        for lp in f_bot.loops:
            co = lp.vert.co
            lp[uv_layer].uv = _clamp_uv(0.5 + co.x * 0.45, 0.25 + co.y * 0.14, 0.05, 0.65)
    if cap_top:
        f_top = bm.faces.new(rings[-1])
        f_top.material_index = mat_indices[-1]
        for lp in f_top.loops:
            co = lp.vert.co
            lp[uv_layer].uv = _clamp_uv(0.5 + co.x * 0.45, 0.35 + co.y * 0.14, 0.10, 0.65)


def add_pedestal_and_shaft(bm, uv_layer) -> None:
    """Build stepped octagonal pedestal base (0..0.50m, r=0.88->0.62) & fluted shaft (0.45..1.45m)."""
    # Material indices: 0 = sandstone, 1 = sandstone_rune, 2 = bronze, 3 = ember
    # 1. Step 1 (z = 0.00..0.18m, r = 0.88 -> 0.81)
    _add_oct_frustum(
        bm,
        uv_layer,
        z_rings=[(0.00, 0.88), (0.14, 0.86), (0.18, 0.81)],
        mat_indices=[0, 0],
        uv_v_ranges=[(0.01, 0.18), (0.18, 0.24)],
        cap_bottom=True,
        cap_top=True,
    )
    # 2. Step 2 (z = 0.16..0.34m, r = 0.77 -> 0.69)
    _add_oct_frustum(
        bm,
        uv_layer,
        z_rings=[(0.16, 0.77), (0.30, 0.74), (0.34, 0.69)],
        mat_indices=[0, 0],
        uv_v_ranges=[(0.22, 0.40), (0.40, 0.46)],
        cap_bottom=False,
        cap_top=True,
    )
    # 3. Step 3 with recessed glowing orange-gold rune band (z = 0.32..0.50m, r = 0.66 -> 0.62)
    _add_oct_frustum(
        bm,
        uv_layer,
        z_rings=[
            (0.32, 0.66),
            (0.365, 0.655),
            (0.37, 0.618),
            (0.445, 0.618),
            (0.45, 0.650),
            (0.475, 0.640),
            (0.50, 0.560),
        ],
        mat_indices=[0, 1, 1, 1, 0, 0],
        uv_v_ranges=[
            (0.46, 0.54),
            (0.73, 0.76),
            (0.76, 0.96),
            (0.96, 0.99),
            (0.56, 0.62),
            (0.62, 0.68),
        ],
        cap_bottom=False,
        cap_top=True,
    )

    # 4. Fluted sandstone shaft (z = 0.45..1.20m), 24 segments (8 flutes centered on octagonal faces)
    segs = 24
    # (z, r_ridge, flute_depth)
    shaft_profile = [
        (0.45, 0.54, 0.018),
        (0.53, 0.49, 0.036),
        (0.72, 0.43, 0.042),
        (0.96, 0.39, 0.042),
        (1.18, 0.44, 0.032),
        (1.22, 0.47, 0.015),
    ]
    shaft_rings = []
    for z, r_out, depth in shaft_profile:
        ring = []
        for i in range(segs):
            # i = 1 -> 90 deg (+Y), i % 3 == 1 are the 8 flute troughs centered on cardinal & diagonal axes
            ang = math.pi * 0.5 + (i - 1) * (2.0 * math.pi / segs)
            r = r_out - (depth if (i % 3 == 1) else 0.0)
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        shaft_rings.append(ring)

    for k in range(len(shaft_rings) - 1):
        r0 = shaft_rings[k]
        r1 = shaft_rings[k + 1]
        z0 = shaft_profile[k][0]
        z1 = shaft_profile[k + 1][0]
        v0 = 0.14 + ((z0 - 0.45) / 0.77) * 0.54
        v1 = 0.14 + ((z1 - 0.45) / 0.77) * 0.54
        for i in range(segs):
            ni = (i + 1) % segs
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            f.material_index = 0
            u0 = (i / segs) * 2.0
            u1 = ((i + 1) / segs) * 2.0
            for lp, uv_val in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                lp[uv_layer].uv = uv_val

    # 5. Upper rune collar & lotus capital supporting the bronze bowl (z = 1.18..1.45m)
    _add_oct_frustum(
        bm,
        uv_layer,
        z_rings=[
            (1.18, 0.47),
            (1.24, 0.53),
            (1.245, 0.495),
            (1.345, 0.495),
            (1.35, 0.555),
            (1.45, 0.645),
        ],
        mat_indices=[0, 1, 1, 1, 0],
        uv_v_ranges=[
            (0.50, 0.60),
            (0.73, 0.76),
            (0.76, 0.96),
            (0.96, 0.99),
            (0.32, 0.66),
        ],
        cap_bottom=False,
        cap_top=True,
    )

    # 6. Front carved sandstone keystone bracket under the +Y forward spout (z = 1.18..1.48m)
    keystone_pts = [
        # (y_back, y_front, z, half_w)
        (0.36, 0.48, 1.12, 0.10),
        (0.38, 0.56, 1.24, 0.13),
        (0.40, 0.66, 1.38, 0.15),
        (0.42, 0.70, 1.48, 0.13),
    ]
    k_rings = []
    for yb, yf, z, hw in keystone_pts:
        k_rings.append([
            bm.verts.new((-hw, yb, z)),
            bm.verts.new((+hw, yb, z)),
            bm.verts.new((+hw * 0.82, yf, z)),
            bm.verts.new((-hw * 0.82, yf, z)),
        ])
    for k in range(len(k_rings) - 1):
        r0, r1 = k_rings[k], k_rings[k + 1]
        for i in range(4):
            ni = (i + 1) % 4
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            f.material_index = 0
            for lp in f.loops:
                co = lp.vert.co
                lp[uv_layer].uv = _clamp_uv(0.5 + co.x * 1.4, 0.25 + (co.z - 1.12) * 0.9, 0.16, 0.66)
    f_kbot = bm.faces.new(list(reversed(k_rings[0])))
    f_kbot.material_index = 0
    for lp in f_kbot.loops:
        lp[uv_layer].uv = (0.5, 0.32)
    f_ktop = bm.faces.new(k_rings[-1])
    f_ktop.material_index = 0
    for lp in f_ktop.loops:
        lp[uv_layer].uv = (0.5, 0.58)


def add_curved_buttresses(bm, uv_layer) -> None:
    """Build 4 curving ornamental sandstone buttresses at diagonal corners supporting the bronze bowl."""
    # Spine in (r_inner, r_outer, z, half_width)
    spine = [
        (0.44, 0.74, 0.30, 0.088),  # Rooted onto Step 2/3 plinth
        (0.44, 0.72, 0.45, 0.082),
        (0.40, 0.62, 0.65, 0.068),
        (0.36, 0.58, 0.88, 0.062),  # Graceful inward waist
        (0.38, 0.63, 1.10, 0.066),
        (0.44, 0.69, 1.30, 0.072),  # Curving outward toward bowl belly
        (0.48, 0.70, 1.45, 0.076),
        (0.50, 0.67, 1.53, 0.066),  # Nestled snugly into bronze bowl lower belly
    ]

    for k in range(4):
        ang = math.pi * 0.25 + k * (math.pi * 0.5)
        rot_m = Matrix.Rotation(ang, 4, "Z")

        # 8-vertex chamfered octagonal-like cross section around each buttress slice?
        # Keep clean 6-point chamfered rib profile per slice: inner-left, inner-right, outer-right-bevel, outer-mid-right, outer-mid-left, outer-left-bevel
        sec_rings = []
        for idx, (ri, ro, z, hw) in enumerate(spine):
            bev = hw * 0.72
            r_mid = ro - 0.022
            pts_local = [
                Vector((ri, -hw, z)),
                Vector((ri, +hw, z)),
                Vector((r_mid, +hw, z)),
                Vector((ro, +bev, z)),
                Vector((ro, -bev, z)),
                Vector((r_mid, -hw, z)),
            ]
            sec_rings.append([bm.verts.new(rot_m @ p) for p in pts_local])

        n_pts = 6
        for s in range(len(sec_rings) - 1):
            r0 = sec_rings[s]
            r1 = sec_rings[s + 1]
            v0 = 0.16 + (s / (len(sec_rings) - 1)) * 0.50
            v1 = 0.16 + ((s + 1) / (len(sec_rings) - 1)) * 0.50
            # Topmost cap segment (s == len-2) transitions to bronze clasp cap (mat 2)
            mat_i = 2 if s == len(sec_rings) - 2 else 0
            if mat_i == 2:
                v0, v1 = 0.12, 0.42
            for p_i in range(n_pts):
                np_i = (p_i + 1) % n_pts
                f = bm.faces.new((r0[p_i], r0[np_i], r1[np_i], r1[p_i]))
                f.material_index = mat_i
                u0 = p_i / n_pts
                u1 = (p_i + 1) / n_pts
                for lp, uv_val in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                    lp[uv_layer].uv = uv_val

        # Cap ends
        f_bot = bm.faces.new(list(reversed(sec_rings[0])))
        f_bot.material_index = 0
        for lp in f_bot.loops:
            lp[uv_layer].uv = (0.5, 0.25)
        f_top = bm.faces.new(sec_rings[-1])
        f_top.material_index = 2
        for lp in f_top.loops:
            lp[uv_layer].uv = (0.5, 0.28)


def add_bronze_bowl_and_embers(bm, uv_layer) -> None:
    """Build 16-sided bronze fire bowl (r=0.85m, z=1.40..1.85m) with front channel notch & ember bed."""
    segs = 16
    # Vertex i=0 at 78.75 deg, i=1 at 101.25 deg -> segment i=0..1 is centered squarely at +Y (90 deg)!
    angles = [math.pi * 0.5 + (i - 0.5) * (2.0 * math.pi / segs) for i in range(segs)]

    # Bowl cross-section loop: outer bottom -> outer rim -> top lip -> inner step -> inner floor
    # Note: for i in {0, 1} (flanking the +Y front channel), top rim vertices drop to open the spout throat!
    # Profile vertices: (z, r, v_uv, is_rim_lip)
    profile = [
        (1.40, 0.48, 0.06, False),  # 0: bottom outer hub
        (1.48, 0.66, 0.18, False),  # 1: lower belly
        (1.60, 0.78, 0.34, False),  # 2: mid stepped ring
        (1.66, 0.76, 0.44, False),  # 3: recessed frieze step
        (1.76, 0.83, 0.60, False),  # 4: upper flare
        (1.80, 0.85, 0.72, True),   # 5: outer rim peak (r = 0.85m)
        (1.85, 0.83, 0.84, True),   # 6: top rim crown
        (1.85, 0.74, 0.92, True),   # 7: inner rim bevel
        (1.76, 0.69, 0.74, True),   # 8: inner upper wall
        (1.62, 0.59, 0.46, False),  # 9: inner bowl lower wall
        (1.56, 0.52, 0.28, False),  # 10: inner bowl floor edge
    ]

    rings = []
    for p_idx, (z, r, _v, is_rim) in enumerate(profile):
        ring = []
        for i, ang in enumerate(angles):
            zi = z
            ri = r
            if i in (0, 1) and is_rim:
                # Open the +Y front channel throat cleanly at z ~ 1.62..1.66m
                if p_idx in (5, 6):
                    zi = 1.65
                elif p_idx in (7, 8):
                    zi = 1.64
            ring.append(bm.verts.new((ri * math.cos(ang), ri * math.sin(ang), zi)))
        rings.append(ring)

    # Connect rings around the perimeter
    for p_idx in range(len(profile) - 1):
        r0 = rings[p_idx]
        r1 = rings[p_idx + 1]
        v0 = profile[p_idx][2]
        v1 = profile[p_idx + 1][2]
        for i in range(segs):
            ni = (i + 1) % segs
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            f.material_index = 2
            u0 = (i / segs) * 2.0
            u1 = ((i + 1) / segs) * 2.0
            for lp, uv_val in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                lp[uv_layer].uv = uv_val

    # Cap bottom hub & inner bowl floor
    f_bot = bm.faces.new(list(reversed(rings[0])))
    f_bot.material_index = 2
    for lp in f_bot.loops:
        lp[uv_layer].uv = (0.5, 0.12)

    f_floor = bm.faces.new(rings[-1])
    f_floor.material_index = 2
    for lp in f_floor.loops:
        lp[uv_layer].uv = (0.5, 0.28)

    # Decorative rear (-Y) flush bronze crest medallion so back is clearly distinct from front spout
    med_x = 0.17
    med_verts = [
        bm.verts.new((-med_x, -0.78, 1.56)),
        bm.verts.new((+med_x, -0.78, 1.56)),
        bm.verts.new((+med_x * 1.15, -0.84, 1.72)),
        bm.verts.new((0.0, -0.845, 1.88)),
        bm.verts.new((-med_x * 1.15, -0.84, 1.72)),
    ]
    med_back = [
        bm.verts.new((-med_x * 0.85, -0.72, 1.58)),
        bm.verts.new((+med_x * 0.85, -0.72, 1.58)),
        bm.verts.new((+med_x * 0.95, -0.76, 1.72)),
        bm.verts.new((0.0, -0.76, 1.84)),
        bm.verts.new((-med_x * 0.95, -0.76, 1.72)),
    ]
    f_mfront = bm.faces.new(list(reversed(med_verts)))
    f_mfront.material_index = 2
    for lp in f_mfront.loops:
        co = lp.vert.co
        lp[uv_layer].uv = _clamp_uv(0.5 + co.x * 2.2, 0.75 + (co.z - 1.56) * 0.65, 0.54, 0.96)
    for i in range(5):
        ni = (i + 1) % 5
        f_ms = bm.faces.new((med_verts[i], med_verts[ni], med_back[ni], med_back[i]))
        f_ms.material_index = 2
        for lp in f_ms.loops:
            lp[uv_layer].uv = (0.5, 0.65)

    # Glowing Ember Ash Bed mound inside bowl (mat_idx = 3 -> mat_brazier_ember)
    # 3 concentric faceted rings + center apex, z = 1.58..1.68m
    ember_center = bm.verts.new((0.0, 0.0, 1.685))
    e_rings = []
    e_specs = [
        (0.26, 1.665, 0.014),
        (0.48, 1.640, 0.018),
        (0.68, 1.605, 0.010),
    ]
    for r_idx, (er, ez, amp) in enumerate(e_specs):
        ering = []
        for i, ang in enumerate(angles):
            # Subtle irregular coal chunk facet heights
            dz = amp * math.sin(i * 2.3 + r_idx * 1.7)
            ering.append(bm.verts.new((er * math.cos(ang), er * math.sin(ang), ez + dz)))
        e_rings.append(ering)

    for i in range(segs):
        ni = (i + 1) % segs
        f_c = bm.faces.new((ember_center, e_rings[0][i], e_rings[0][ni]))
        f_c.material_index = 3
        for lp in f_c.loops:
            co = lp.vert.co
            lp[uv_layer].uv = _clamp_uv(0.5 + co.x * 0.28, 0.235 + co.y * 0.28, 0.03, 0.44)

    for k in range(len(e_rings) - 1):
        r0, r1 = e_rings[k], e_rings[k + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            f_q = bm.faces.new((r0[i], r1[i], r1[ni], r0[ni]))
            f_q.material_index = 3
            for lp in f_q.loops:
                co = lp.vert.co
                lp[uv_layer].uv = _clamp_uv(0.5 + co.x * 0.28, 0.235 + co.y * 0.28, 0.03, 0.44)


def add_forward_spout_channel(bm, uv_layer) -> None:
    """Build flared forward bronze wind-flame spout/channel facing +Y Blender (-Z Godot)."""
    # Swept U-trough + side walls + beveled prow keel from y = +0.52m out to y = +1.00m
    # Cross-section stations along Y: (y, half_inner_w, half_outer_w, z_keel, z_floor_in, z_wall_top)
    stations = [
        (0.52, 0.145, 0.215, 1.43, 1.56, 1.81),  # Seated under ember rim & inside bowl wall
        (0.73, 0.165, 0.245, 1.48, 1.63, 1.87),  # Bowl rim throat
        (0.88, 0.195, 0.275, 1.56, 1.66, 1.85),  # Mid flared trough
        (1.00, 0.228, 0.295, 1.63, 1.69, 1.80),  # Flared beak tip at exact y = +1.00m
    ]

    sec_rings = []
    for y, wi, wo, zk, zf, zt in stations:
        pts = [
            (0.0, y, zk),
            (+wo * 0.72, y, zf - 0.06),
            (+wo, y, zt),
            (+wi, y, zt),
            (+wi * 0.85, y, zf),
            (-wi * 0.85, y, zf),
            (-wi, y, zt),
            (-wo, y, zt),
            (-wo * 0.72, y, zf - 0.06),
        ]
        sec_rings.append([bm.verts.new(p) for p in pts])

    n_pts = 9
    for s in range(len(sec_rings) - 1):
        r0, r1 = sec_rings[s], sec_rings[s + 1]
        for i in range(n_pts):
            ni = (i + 1) % n_pts
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            f.material_index = 2
            # Face indices: 3,4,5 = inner trough channel floor/walls -> map chevrons pointing +Y!
            if i in (3, 4, 5):
                for lp in f.loops:
                    co = lp.vert.co
                    u_v = 0.50 + co.x * 1.45
                    v_v = 0.56 + max(0.0, min(1.0, (co.y - 0.52) / 0.48)) * 0.38
                    lp[uv_layer].uv = _clamp_uv(u_v, v_v, 0.54, 0.96)
            else:
                for lp in f.loops:
                    co = lp.vert.co
                    u_v = co.y * 1.6 + co.x * 0.8
                    v_v = 0.10 + max(0.0, min(1.0, (co.z - 1.42) / 0.45)) * 0.36
                    lp[uv_layer].uv = _clamp_uv(u_v, v_v, 0.06, 0.48)

    f_back = bm.faces.new(sec_rings[0])
    f_back.material_index = 2
    for lp in f_back.loops:
        co = lp.vert.co
        lp[uv_layer].uv = _clamp_uv(0.5 + co.x * 1.5, 0.12 + (co.z - 1.43) * 0.8, 0.06, 0.48)

    f_front = bm.faces.new(list(reversed(sec_rings[-1])))
    f_front.material_index = 2
    for lp in f_front.loops:
        co = lp.vert.co
        lp[uv_layer].uv = _clamp_uv(0.5 + co.x * 1.5, 0.56 + (co.z - 1.62) * 1.5, 0.54, 0.96)


def add_wind_vanes(bm, uv_layer) -> None:
    """Build 2 swept desert bronze wind-vanes/fins on [-X/+X] bowl rim, slightly tilted forward."""
    for sx in (-1.0, 1.0):
        # 1. Sculpted beveled bronze wing-root clasp hugging the outer bowl curve
        sock_stations = [
            # (x_abs, y_back, y_front, z_bot, z_top)
            (0.68, -0.14, +0.18, 1.58, 1.83),
            (0.79, -0.11, +0.20, 1.63, 1.85),
            (0.865, -0.05, +0.21, 1.69, 1.82),
        ]
        s_rings = []
        for xa, yb, yf, zb, zt in sock_stations:
            x = sx * xa
            pts = [
                (x, yb, zb),
                (x, yf, zb),
                (x, yf - 0.03, zt),
                (x, yb + 0.04, zt),
            ]
            verts = [bm.verts.new(p) for p in pts]
            if sx < 0:
                verts = [verts[0], verts[3], verts[2], verts[1]]
            s_rings.append(verts)
        for s in range(len(s_rings) - 1):
            r0, r1 = s_rings[s], s_rings[s + 1]
            for i in range(4):
                ni = (i + 1) % 4
                f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
                f.material_index = 2
                for lp in f.loops:
                    co = lp.vert.co
                    lp[uv_layer].uv = _clamp_uv(0.5 + co.y * 2.1, 0.08 + (co.z - 1.58) * 1.25, 0.06, 0.48)
        for cap_r, rev in ((s_rings[0], True), (s_rings[-1], False)):
            f_c = bm.faces.new(list(reversed(cap_r)) if rev else cap_r)
            f_c.material_index = 2
            for lp in f_c.loops:
                co = lp.vert.co
                lp[uv_layer].uv = _clamp_uv(0.5 + co.y * 2.1, 0.08 + (co.z - 1.58) * 1.25, 0.06, 0.48)

        # 2. Main swept bronze wing-fin blade (flared outward & forward, max |x| = 0.905 + 0.020 = 0.925m -> 1.85m)
        # Stations along wing span: (x_abs, y_lead, y_trail, z_center, thickness)
        wing_stations = [
            (0.76, +0.18, -0.10, 1.74, 0.038),
            (0.845, +0.24, -0.04, 1.88, 0.030),
            (0.905, +0.32, +0.04, 2.02, 0.020),  # Outer widest wing crest: 0.905 + 0.020 = 0.925m
            (0.895, +0.40, +0.14, 2.13, 0.015),  # Swept forward upper blade
            (0.86, +0.46, +0.26, 2.20, 0.008),   # Sharp beveled wind-fin tip
        ]
        w_rings = []
        for xa, yl, yt, zc, th in wing_stations:
            ym = (yl + yt) * 0.5
            pts = [
                (sx * xa, yl, zc + 0.012),
                (sx * (xa + th), ym, zc),
                (sx * xa, yt, zc - 0.016),
                (sx * (xa - th), ym, zc),
            ]
            verts = [bm.verts.new(p) for p in pts]
            if sx < 0:
                verts = [verts[0], verts[3], verts[2], verts[1]]
            w_rings.append(verts)

        for s in range(len(w_rings) - 1):
            r0, r1 = w_rings[s], w_rings[s + 1]
            v0 = 0.55 + (s / (len(w_rings) - 1)) * 0.40
            v1 = 0.55 + ((s + 1) / (len(w_rings) - 1)) * 0.40
            for i in range(4):
                ni = (i + 1) % 4
                f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
                f.material_index = 2
                u0, u1 = 0.1 + (i / 4.0) * 1.4, 0.1 + ((i + 1) / 4.0) * 1.4
                for lp, uv_val in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                    lp[uv_layer].uv = uv_val
        for cap_r, rev in ((w_rings[0], True), (w_rings[-1], False)):
            f_c = bm.faces.new(list(reversed(cap_r)) if rev else cap_r)
            f_c.material_index = 2
            for lp in f_c.loops:
                lp[uv_layer].uv = (0.5, 0.78)

        # 3. Secondary inner fin feather rib tucked beside main blade for layered richness
        rib_stations = [
            (0.75, +0.15, -0.05, 1.72, 0.024),
            (0.835, +0.25, +0.06, 1.86, 0.018),
            (0.855, +0.34, +0.18, 1.98, 0.010),
        ]
        r_rings = []
        for xa, yl, yt, zc, th in rib_stations:
            ym = (yl + yt) * 0.5
            pts = [
                (sx * xa, yl, zc + 0.008),
                (sx * (xa + th), ym, zc),
                (sx * xa, yt, zc - 0.010),
                (sx * (xa - th), ym, zc),
            ]
            verts = [bm.verts.new(p) for p in pts]
            if sx < 0:
                verts = [verts[0], verts[3], verts[2], verts[1]]
            r_rings.append(verts)
        for s in range(len(r_rings) - 1):
            r0, r1 = r_rings[s], r_rings[s + 1]
            v0 = 0.56 + (s / (len(r_rings) - 1)) * 0.36
            v1 = 0.56 + ((s + 1) / (len(r_rings) - 1)) * 0.36
            for i in range(4):
                ni = (i + 1) % 4
                f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
                f.material_index = 2
                u0, u1 = 0.1 + (i / 4.0) * 1.2, 0.1 + ((i + 1) / 4.0) * 1.2
                for lp, uv_val in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                    lp[uv_layer].uv = uv_val
        for cap_r, rev in ((r_rings[0], True), (r_rings[-1], False)):
            f_c = bm.faces.new(list(reversed(cap_r)) if rev else cap_r)
            f_c.material_index = 2
            for lp in f_c.loops:
                lp[uv_layer].uv = (0.5, 0.75)


def add_swirling_flame_tongue(
    bm,
    uv_layer,
    base_pos: tuple[float, float, float],
    r_base: float,
    height: float,
    twist_rad: float,
    lean_xy: tuple[float, float],
    segs: int = 6,
    rings_n: int = 6,
) -> None:
    """Build a faceted twisting flame tongue rising from base_pos to base_pos.z + height."""
    bx, by, bz = base_pos
    lx, ly = lean_xy
    rings = []
    ts = [i / rings_n for i in range(rings_n + 1)]
    for t in ts[:-1]:
        # Teardrop flame belly near t=0.22 tapering sharply toward tip
        r_scale = (1.0 - t ** 1.35) * (1.0 + 0.28 * math.sin(math.pi * min(1.0, t * 1.1)))
        r = max(0.012, r_base * r_scale)
        z = bz + t * height
        # Swirling centerline + subtle forward wind pull
        cx = bx + lx * (t ** 1.4) + 0.025 * math.sin(t * math.pi * 1.8) * r_base * 3.0
        cy = by + ly * (t ** 1.4) + 0.020 * math.cos(t * math.pi * 1.6) * r_base * 3.0
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs + twist_rad * t
            # Faceted flame ridge asymmetry
            ridge = 1.0 + 0.16 * (1 if s % 2 == 0 else -1)
            ring.append(bm.verts.new((cx + r * ridge * math.cos(ang), cy + r * ridge * math.sin(ang), z)))
        rings.append((t, ring))

    tip_v = bm.verts.new((bx + lx, by + ly, bz + height))

    # Bottom cap
    f_bot = bm.faces.new(list(reversed(rings[0][1])))
    f_bot.material_index = 0
    for lp in f_bot.loops:
        lp[uv_layer].uv = (0.5, 0.52)

    # Side rings
    for k in range(len(rings) - 1):
        t0, r0 = rings[k]
        t1, r1 = rings[k + 1]
        v0 = 0.52 + t0 * 0.45
        v1 = 0.52 + t1 * 0.45
        for s in range(segs):
            ns = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))
            f.material_index = 0
            u0 = s / segs
            u1 = (s + 1) / segs
            for lp, uv_val in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                lp[uv_layer].uv = uv_val

    # Tip cone triangles
    t_last, r_last = rings[-1]
    v_last = 0.52 + t_last * 0.45
    for s in range(segs):
        ns = (s + 1) % segs
        f = bm.faces.new((r_last[s], r_last[ns], tip_v))
        f.material_index = 0
        u0 = s / segs
        u1 = (s + 1) / segs
        for lp, uv_val in zip(f.loops, [(u0, v_last), (u1, v_last), (0.5 * (u0 + u1), 0.98)]):
            lp[uv_layer].uv = uv_val


def _finalize_bmesh_object(name: str, bm, materials: list, collection) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    for f in bm.faces:
        f.smooth = False

    mesh = bpy.data.meshes.new(f"{name}_mesh")
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = False

    for mat in materials:
        mesh.materials.append(mat)

    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


def build_model() -> None:
    if HAS_PIL:
        sand_p, bronze_p, flame_p = generate_textures()
    else:
        subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
        sand_p = os.path.join(HERE, "tex_brazier_sandstone.png")
        bronze_p = os.path.join(HERE, "tex_brazier_bronze.png")
        flame_p = os.path.join(HERE, "tex_brazier_ember_flame.png")

    clear_scene()
    col = bpy.context.scene.collection

    mat_sandstone = make_mat(
        "mat_brazier_sandstone",
        sand_p,
        roughness=0.88,
        tint=(0.80, 0.62, 0.39, 1.0),
        metallic=0.0,
        emit_strength=0.0,
    )
    mat_sandstone_rune = make_mat(
        "mat_brazier_sandstone_rune",
        sand_p,
        roughness=0.55,
        tint=(0.95, 0.62, 0.22, 1.0),
        metallic=0.0,
        emit_strength=1.15,
    )
    mat_bronze = make_mat(
        "mat_brazier_bronze",
        bronze_p,
        roughness=0.42,
        tint=(0.48, 0.36, 0.24, 1.0),
        metallic=0.72,
        emit_strength=0.0,
    )
    mat_ember = make_mat(
        "mat_brazier_ember",
        flame_p,
        roughness=0.72,
        tint=(0.95, 0.38, 0.10, 1.0),
        metallic=0.0,
        emit_strength=1.25,
    )
    mat_flame = make_mat(
        "mat_brazier_flame",
        flame_p,
        roughness=0.22,
        tint=(1.00, 0.66, 0.16, 1.0),
        metallic=0.0,
        emit_strength=2.80,
    )

    # 1. BrazierBody: sandstone pedestal, fluted shaft, 4 buttresses, bronze bowl, 2 wind-vanes, +Y spout, ember bed
    bm_body = bmesh.new()
    uv_body = bm_body.loops.layers.uv.verify()
    add_pedestal_and_shaft(bm_body, uv_body)
    add_curved_buttresses(bm_body, uv_body)
    add_bronze_bowl_and_embers(bm_body, uv_body)
    add_forward_spout_channel(bm_body, uv_body)
    add_wind_vanes(bm_body, uv_body)
    _finalize_bmesh_object(
        "BrazierBody",
        bm_body,
        [mat_sandstone, mat_sandstone_rune, mat_bronze, mat_ember],
        col,
    )

    # 2. FlameCore: separate mesh object (z = 1.65..2.35m) so Godot toggles FlameCore visibility cleanly
    bm_flame = bmesh.new()
    uv_flame = bm_flame.loops.layers.uv.verify()
    flame_specs = [
        # (base_pos, r_base, height, twist_rad, lean_xy)
        ((0.00, 0.00, 1.65), 0.26, 0.70, +1.35, (0.00, +0.09)),   # Tall central swirling core spire -> z=2.35m
        ((0.00, 0.17, 1.65), 0.15, 0.46, -0.95, (0.00, +0.21)),   # Forward tongue leaning toward +Y spout
        ((-0.20, 0.03, 1.65), 0.14, 0.49, +1.15, (-0.04, +0.10)), # Left swirling wisp
        ((+0.20, 0.03, 1.65), 0.14, 0.47, +1.05, (+0.04, +0.10)), # Right swirling wisp
        ((-0.11, -0.17, 1.65), 0.13, 0.43, +1.20, (+0.05, +0.07)),# Rear-left lick
        ((+0.11, -0.17, 1.65), 0.12, 0.40, -1.05, (-0.05, +0.07)),# Rear-right lick
    ]
    for base_pos, r_b, h_f, tw, lean in flame_specs:
        add_swirling_flame_tongue(bm_flame, uv_flame, base_pos, r_b, h_f, tw, lean, segs=6, rings_n=6)
    _finalize_bmesh_object("FlameCore", bm_flame, [mat_flame], col)

    blend_path = os.path.join(HERE, "wind_flame_brazier.blend")
    glb_path = os.path.join(HERE, "wind_flame_brazier.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print("DONE wind_flame_brazier ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
