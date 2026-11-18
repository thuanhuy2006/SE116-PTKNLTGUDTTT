"""
Tạo asset 3D: Oasis Shore Rocks (Cụm đá sa thạch bờ nước bám rêu & cỏ ẩm)
Thư mục nguồn: assets/models/desert/oasis_shore_rocks/
Đầu ra:
  - tex_oasis_wet_sandstone.png (512x512 đá sa thạch vàng cam phân lớp địa chất, chân sẫm ẩm nước)
  - tex_oasis_moss.png          (512x512 rêu ẩm & cỏ nước xanh rêu bám đá)
  - oasis_shore_rocks.blend
  - oasis_shore_rocks.glb
Quy cách:
  - Kích thước mục tiêu: X ~ 2.75m, Blender Y (Godot Z) ~ 2.15m, Blender Z (Godot Y) ~ 1.25m
  - Đáy chạm mặt đất min_z = 0.0 (min_height_godot == 0.0)
  - Mặt trước hướng +Y trong Blender (-Z trong Godot)
  - Blender 5.2: f.smooth = False trên mọi face, không dùng mesh.use_auto_smooth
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
    from mathutils import Matrix
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    from PIL import Image, ImageDraw, ImageFilter
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

HERE = os.path.dirname(os.path.abspath(__file__))

TARGET_W = 2.75
TARGET_D = 2.15
TARGET_H = 1.25


def _periodic_noise_grid(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    """Sinh nhiễu mịn liền mạch theo trục ngang X (tileable horizontally)."""
    rng = np.random.default_rng(seed)
    gh = max(3, h // scale)
    gw = max(3, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    tiled = np.tile(grid, (1, 3))
    img = Image.fromarray((tiled * 255).astype(np.uint8), mode="L").resize((w * 3, h), Image.Resampling.BICUBIC)
    arr = np.asarray(img, dtype=np.float32) / 255.0
    return arr[:, w : 2 * w]


def generate_textures() -> tuple[str, str]:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")

    S = 512
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    u = xx / S                      # 0..1 trái -> phải (periodic)
    v_top_down = yy / S             # 0 ở đỉnh ảnh (UV v=1), 1 ở đáy ảnh (UV v=0)
    h_norm = 1.0 - v_top_down       # 0 ở đáy đá (ẩm), 1 ở đỉnh đá (khô nắng)

    # =========================================================================
    # 1. tex_oasis_wet_sandstone.png (512x512)
    # =========================================================================
    n_large = _periodic_noise_grid(S, S, 44, 2101)
    n_med = _periodic_noise_grid(S, S, 16, 2102)
    n_fine = _periodic_noise_grid(S, S, 5, 2103)

    # Sóng uốn lượn tự nhiên của các lớp trầm tích sa thạch (tuần hoàn theo u)
    warp = (
        0.026 * np.sin(u * 2.0 * math.pi + n_large * 2.1)
        + 0.012 * np.cos(u * 4.0 * math.pi - 0.8)
        + (n_large - 0.5) * 0.036
    )
    strata_coord = h_norm + warp

    # Vân địa chất đa tầng rõ nét nhưng ấm sáng (tránh tối xỉn)
    band1 = np.sin(strata_coord * 14.0 * math.pi) * 0.5 + 0.5
    band2 = np.sin(strata_coord * 30.0 * math.pi + 0.9) * 0.5 + 0.5
    strata = 0.68 * band1 + 0.32 * band2

    # Bảng màu đá sa thạch vàng cam nắng ấm đặc trưng desert oasis
    r = 0.88 + (strata - 0.5) * 0.16 + (n_med - 0.5) * 0.07 + (n_fine - 0.5) * 0.04
    g = 0.62 + (strata - 0.5) * 0.14 + (n_med - 0.5) * 0.06 + (n_fine - 0.5) * 0.03
    b = 0.35 + (strata - 0.5) * 0.09 + (n_med - 0.5) * 0.04 + (n_fine - 0.5) * 0.03

    # Điểm sáng gờ phân lớp sa thạch
    ridge_hi = np.clip((np.sin(strata_coord * 14.0 * math.pi + 0.45) - 0.78) / 0.22, 0.0, 1.0)
    r += ridge_hi * 0.09
    g += ridge_hi * 0.08
    b += ridge_hi * 0.05

    # Khe rạn phân lớp mềm mại (không quá dày đen)
    fissure = np.clip((0.10 - np.abs(np.sin(strata_coord * 8.0 * math.pi + 0.3))) / 0.10, 0.0, 1.0)
    r *= 1.0 - fissure * 0.26
    g *= 1.0 - fissure * 0.28
    b *= 1.0 - fissure * 0.30

    # Vùng chân đá ẩm nước (h_norm < 0.27, ngấm ẩm tự nhiên sát mực nước)
    wet_line = 0.25 + 0.04 * np.sin(u * 4.0 * math.pi + 0.4) + (n_large - 0.5) * 0.08
    wet_mask = np.clip((wet_line - h_norm) / 0.13, 0.0, 1.0)
    wet_mask = wet_mask * wet_mask * (3.0 - 2.0 * wet_mask)

    # Phần chân sẫm ẩm nước + phớt nhẹ rêu khoáng sát chân nước
    moss_seep = np.clip((0.13 - h_norm + (n_med - 0.5) * 0.07) / 0.11, 0.0, 1.0)
    r = r * (1.0 - wet_mask * 0.46) + wet_mask * 0.04
    g = g * (1.0 - wet_mask * 0.43) + wet_mask * 0.04 + moss_seep * 0.05
    b = b * (1.0 - wet_mask * 0.48) + wet_mask * 0.02

    # Hạt cát khoáng tự nhiên trên bề mặt đá
    speck_dark = (n_fine < 0.11).astype(np.float32) * 0.08
    speck_light = (n_fine > 0.89).astype(np.float32) * 0.07
    r = np.clip(r - speck_dark + speck_light, 0.0, 1.0)
    g = np.clip(g - speck_dark + speck_light * 0.9, 0.0, 1.0)
    b = np.clip(b - speck_dark + speck_light * 0.7, 0.0, 1.0)

    sand_img = Image.fromarray((np.stack([r, g, b], axis=-1) * 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(sand_img, "RGBA")

    # Vẽ các đường rạn nhỏ gãy khúc tự nhiên (nhiều đốt ngắn, mảnh, không thành hình chữ Z)
    rng_cr = np.random.default_rng(2150)
    for _ in range(14):
        cx = float(rng_cr.uniform(24, S - 24))
        cy = float(rng_cr.uniform(28, S - 28))
        pts = [(cx, cy)]
        ang = float(rng_cr.uniform(1.05, 2.10))
        steps = int(rng_cr.integers(4, 7))
        for _s in range(steps):
            ang += float(rng_cr.uniform(-0.48, 0.48))
            seg_len = float(rng_cr.uniform(10, 22))
            cx += math.cos(ang) * seg_len
            cy += math.sin(ang) * seg_len
            pts.append((cx, cy))
        sd.line(pts, fill=(78, 44, 22, 110), width=2)
        hi_pts = [(px + 1.5, py + 1.0) for px, py in pts]
        sd.line(hi_pts, fill=(248, 206, 148, 55), width=1)

    sand_img = sand_img.filter(ImageFilter.SMOOTH)
    sandstone_p = os.path.join(HERE, "tex_oasis_wet_sandstone.png")
    sand_img.save(sandstone_p)

    # =========================================================================
    # 2. tex_oasis_moss.png (512x512)
    # =========================================================================
    m_large = _periodic_noise_grid(S, S, 36, 2201)
    m_med = _periodic_noise_grid(S, S, 12, 2202)
    m_fine = _periodic_noise_grid(S, S, 4, 2203)
    m_tuft = _periodic_noise_grid(S, S, 8, 2204)

    # Kết hợp sớ lá cỏ dọc & cụm rêu xốp hữu cơ không chấm tròn nhân tạo
    blade_streak = np.sin(u * 52.0 * math.pi + m_med * 3.2) * 0.5 + 0.5
    tuft_clump = 0.45 * m_large + 0.30 * m_med + 0.15 * m_tuft + 0.10 * m_fine

    # Gốc ẩm rêu xanh đậm -> thân xanh rêu lục -> ngọn cỏ xanh non tươi
    mr = 0.15 + 0.17 * h_norm + 0.12 * tuft_clump + 0.05 * blade_streak
    mg = 0.32 + 0.36 * h_norm + 0.16 * tuft_clump + 0.08 * blade_streak
    mb = 0.10 + 0.09 * h_norm + 0.05 * tuft_clump

    # Mảng tối kẽ rêu tự nhiên
    shadow_pockets = np.clip((0.40 - tuft_clump) / 0.40, 0.0, 1.0)
    mr *= 1.0 - shadow_pockets * 0.32
    mg *= 1.0 - shadow_pockets * 0.28
    mb *= 1.0 - shadow_pockets * 0.24

    # Điểm sáng cụm rêu non tươi tự nhiên (từ noise ngưỡng cao, không chấm tròn)
    bright_moss = np.clip((m_tuft * 0.6 + m_med * 0.4 - 0.62) / 0.30, 0.0, 1.0)
    mr += bright_moss * 0.11
    mg += bright_moss * 0.15
    mb += bright_moss * 0.04

    moss_img = Image.fromarray(
        (np.clip(np.stack([mr, mg, mb], axis=-1), 0.0, 1.0) * 255).astype(np.uint8),
        mode="RGB",
    ).filter(ImageFilter.SMOOTH)
    moss_p = os.path.join(HERE, "tex_oasis_moss.png")
    moss_img.save(moss_p)

    return sandstone_p, moss_p


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, img_path: str, roughness: float, tint: tuple[float, float, float, float]):
    mat = bpy.data.materials.new(name=name)
    if not mat.use_nodes:
        mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path)
    tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.22
    mat.diffuse_color = tint
    nt.nodes.active = tx
    return mat


def _build_angular_ring(
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    z_base: float,
    angles: list[float],
    radii: list[float],
    tilt_x: float = 0.0,
    tilt_y: float = 0.0,
    yaw: float = 0.0,
) -> list[tuple[float, float, float]]:
    ca, sa = math.cos(yaw), math.sin(yaw)
    pts = []
    for ang, r_mul in zip(angles, radii):
        lx = math.cos(ang) * rx * r_mul
        ly = math.sin(ang) * ry * r_mul
        wx = cx + lx * ca - ly * sa
        wy = cy + lx * sa + ly * ca
        dz = tilt_x * (wx - cx) + tilt_y * (wy - cy)
        pts.append((wx, wy, z_base + dz))
    return pts


def add_sandstone_tier(
    bm,
    center: tuple[float, float],
    rx: float,
    ry: float,
    z0: float,
    z1: float,
    angles: list[float],
    bot_radii: list[float],
    mid_radii: list[float],
    top_radii: list[float],
    mid_frac: float = 0.54,
    top_shift: tuple[float, float] = (0.0, 0.0),
    top_tilt: tuple[float, float] = (0.0, 0.0),
    mid_tilt: tuple[float, float] = (0.0, 0.0),
    yaw: float = 0.0,
    bevel: float = 0.020,
    mat_idx: int = 0,
    ground_base: bool = False,
) -> None:
    """Tạo một tầng đá sa thạch cắt vát tự nhiên nhiều mặt, có gờ phân tầng rõ nét."""
    cx, cy = center
    z_mid = z0 + (z1 - z0) * mid_frac
    bot_tilt = (0.0, 0.0) if ground_base else (mid_tilt[0] * 0.4, mid_tilt[1] * 0.4)

    pts_bot = _build_angular_ring(cx, cy, rx, ry, z0, angles, bot_radii, bot_tilt[0], bot_tilt[1], yaw)
    pts_mid = _build_angular_ring(
        cx + top_shift[0] * 0.42,
        cy + top_shift[1] * 0.42,
        rx,
        ry,
        z_mid,
        angles,
        mid_radii,
        mid_tilt[0],
        mid_tilt[1],
        yaw,
    )
    pts_top = _build_angular_ring(
        cx + top_shift[0],
        cy + top_shift[1],
        rx,
        ry,
        z1,
        angles,
        top_radii,
        top_tilt[0],
        top_tilt[1],
        yaw,
    )

    if ground_base:
        pts_bot = [(x, y, max(0.0, z)) for x, y, z in pts_bot]
    else:
        pts_bot = [(x, y, max(0.02, z)) for x, y, z in pts_bot]

    v_bot = [bm.verts.new(p) for p in pts_bot]
    v_mid = [bm.verts.new(p) for p in pts_mid]
    v_top = [bm.verts.new(p) for p in pts_top]

    n = len(angles)
    faces = []
    faces.append(bm.faces.new(list(reversed(v_bot))))
    faces.append(bm.faces.new(v_top))

    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new((v_bot[i], v_bot[j], v_mid[j], v_mid[i])))
        faces.append(bm.faces.new((v_mid[i], v_mid[j], v_top[j], v_top[i])))

    for f in faces:
        f.material_index = mat_idx

    bmesh.ops.recalc_face_normals(bm, faces=faces)

    if bevel > 0.0:
        top_edges = list(faces[1].edges)
        mid_edges = list({e for v in v_mid for e in v.link_edges if not (e.verts[0] in v_bot or e.verts[1] in v_bot)})
        bev_edges = list(set(top_edges) | set(mid_edges))
        bev = bmesh.ops.bevel(
            bm,
            geom=bev_edges,
            offset=bevel,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
        for f in bev.get("faces", []):
            f.material_index = mat_idx


def add_moss_pad(
    bm,
    uv_layer,
    center: tuple[float, float, float],
    rx: float,
    ry: float,
    thickness: float,
    slope: tuple[float, float] = (0.0, 0.0),
    yaw: float = 0.0,
    seed: int = 1,
    mat_idx: int = 1,
) -> None:
    """Tạo mảng rêu xanh ẩm 2 vòng (phẳng êm theo mặt đá, không chóp nhọn, không lơ lửng)."""
    rng = np.random.default_rng(seed)
    cx, cy, cz = center
    segs = 9
    ca, sa = math.cos(yaw), math.sin(yaw)

    outer_bot = []
    outer_top = []
    inner_top = []

    for i in range(segs):
        ang = (2.0 * math.pi * i) / segs + float(rng.uniform(-0.15, 0.15))
        r_mul = float(rng.uniform(0.72, 1.15))
        lx = math.cos(ang) * rx * r_mul
        ly = math.sin(ang) * ry * r_mul
        wx = cx + lx * ca - ly * sa
        wy = cy + lx * sa + ly * ca
        z_surf = cz + slope[0] * (wx - cx) + slope[1] * (wy - cy)

        # Vành ngoài ghim sâu vào đá (-0.03m), mép rêu ôm sát bề mặt đá (+0.008..0.016m)
        outer_bot.append(bm.verts.new((wx, wy, max(0.0, z_surf - 0.032))))
        outer_top.append(bm.verts.new((wx * 0.96 + cx * 0.04, wy * 0.96 + cy * 0.04, max(0.01, z_surf + thickness * 0.35))))

        # Vành trong phẳng rộng tự nhiên, tạo đệm rêu phồng mềm chứ không nhọn kiểu kim tự tháp
        ix = cx + (wx - cx) * 0.52
        iy = cy + (wy - cy) * 0.52
        z_in = cz + slope[0] * (ix - cx) + slope[1] * (iy - cy)
        h_var = float(rng.uniform(0.84, 1.05))
        inner_top.append(bm.verts.new((ix, iy, max(0.015, z_in + thickness * h_var))))

    v_center_bot = bm.verts.new((cx, cy, max(0.0, cz - 0.035)))

    faces = []
    # Mặt đỉnh phẳng mềm nối inner_top (ngon nhẹ không bị nhọn)
    faces.append(bm.faces.new(inner_top))
    for i in range(segs):
        j = (i + 1) % segs
        faces.append(bm.faces.new((outer_top[i], outer_top[j], inner_top[j], inner_top[i])))
        faces.append(bm.faces.new((outer_bot[i], outer_bot[j], outer_top[j], outer_top[i])))
        faces.append(bm.faces.new((v_center_bot, outer_bot[j], outer_bot[i])))

    for f in faces:
        f.material_index = mat_idx
        f.smooth = False
    bmesh.ops.recalc_face_normals(bm, faces=faces)

    for f in faces:
        for lp in f.loops:
            co = lp.vert.co
            dx = (co.x - cx) / max(0.05, rx)
            dy = (co.y - cy) / max(0.05, ry)
            radial = min(1.0, math.hypot(dx, dy))
            u_val = 0.5 + 0.40 * dx
            v_val = 0.80 - 0.56 * radial
            lp[uv_layer].uv = (max(0.04, min(0.96, u_val)), max(0.04, min(0.96, v_val)))


def add_water_grass_tuft(
    bm,
    uv_layer,
    origin: tuple[float, float, float],
    n_blades: int = 7,
    height_range: tuple[float, float] = (0.30, 0.50),
    spread_r: float = 0.08,
    lean: float = 0.16,
    seed: int = 10,
    mat_idx: int = 1,
) -> None:
    """Tạo cụm cỏ nước lá dẹt 3D khép kín (tiết diện tam giác, nhìn rõ từ mọi góc)."""
    rng = np.random.default_rng(seed)
    ox, oy, oz = origin

    for b_idx in range(n_blades):
        yaw = (2.0 * math.pi * b_idx) / n_blades + float(rng.uniform(-0.34, 0.34))
        dir_x, dir_y = math.cos(yaw), math.sin(yaw)
        perp_x, perp_y = -dir_y, dir_x

        rad_off = float(rng.uniform(0.0, spread_r))
        bx = ox + dir_x * rad_off
        by = oy + dir_y * rad_off
        bz = max(0.0, oz)

        bh = float(rng.uniform(height_range[0], height_range[1]))
        b_lean = lean * float(rng.uniform(0.65, 1.35))
        w0 = float(rng.uniform(0.025, 0.036))
        w1 = w0 * 0.62
        th0 = 0.013
        th1 = 0.007

        p0_l = (bx - perp_x * w0, by - perp_y * w0, bz)
        p0_r = (bx + perp_x * w0, by + perp_y * w0, bz)
        p0_b = (bx - dir_x * th0, by - dir_y * th0, bz)

        mx = bx + dir_x * (b_lean * 0.35)
        my = by + dir_y * (b_lean * 0.35)
        mz = bz + bh * 0.55
        p1_l = (mx - perp_x * w1, my - perp_y * w1, mz)
        p1_r = (mx + perp_x * w1, my + perp_y * w1, mz)
        p1_b = (mx - dir_x * th1, my - dir_y * th1, mz)

        tx = bx + dir_x * b_lean
        ty = by + dir_y * b_lean
        tz = bz + bh

        v0_l, v0_r, v0_b = bm.verts.new(p0_l), bm.verts.new(p0_r), bm.verts.new(p0_b)
        v1_l, v1_r, v1_b = bm.verts.new(p1_l), bm.verts.new(p1_r), bm.verts.new(p1_b)
        v_tip = bm.verts.new((tx, ty, tz))

        blade_faces = [
            bm.faces.new((v0_l, v0_b, v0_r)),
            bm.faces.new((v0_l, v0_r, v1_r, v1_l)),
            bm.faces.new((v0_r, v0_b, v1_b, v1_r)),
            bm.faces.new((v0_b, v0_l, v1_l, v1_b)),
            bm.faces.new((v1_l, v1_r, v_tip)),
            bm.faces.new((v1_r, v1_b, v_tip)),
            bm.faces.new((v1_b, v1_l, v_tip)),
        ]
        for f in blade_faces:
            f.material_index = mat_idx
            f.smooth = False
        bmesh.ops.recalc_face_normals(bm, faces=blade_faces)

        for f in blade_faces:
            for lp in f.loops:
                vz = lp.vert.co.z
                t_v = max(0.0, min(1.0, (vz - bz) / max(0.05, bh)))
                u_val = 0.22 + 0.56 * ((b_idx % 3) / 2.0)
                v_val = 0.08 + 0.88 * t_v
                lp[uv_layer].uv = (u_val, v_val)


def apply_sandstone_uv(bm, uv_layer, max_h: float) -> None:
    """Chiếu UV địa chất: chân dưới giữ vùng ẩm sẫm, các bậc trên giữ tầng sa thạch vàng cam."""
    bm.normal_update()
    for f in bm.faces:
        f.smooth = False
        if f.material_index != 0:
            continue
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if az >= 0.70:
                u_val = (v.x * 0.42 + v.y * 0.14) + 0.5
                if v.z <= 0.28:
                    # Bậc sát mép nước vẫn mang sắc ẩm
                    v_val = 0.16 + 0.16 * (v.z / 0.28) + (0.04 * (1.0 - v.y))
                else:
                    # Mặt bậc khô/trung bình nằm gọn trong vùng đá sa thạch tầng (0.36..0.94)
                    v_val = 0.42 + 0.46 * ((v.z - 0.28) / max(0.2, max_h - 0.28)) - v.y * 0.06
                lp[uv_layer].uv = (u_val, max(0.14, min(0.95, v_val)))
            else:
                u_val = (v.y * 0.42 + 0.5) if ax >= ay else (v.x * 0.42 + 0.5)
                v_val = 0.03 + 0.93 * (v.z / max_h)
                lp[uv_layer].uv = (u_val, max(0.02, min(0.98, v_val)))


def fit_and_ground_mesh(bm) -> tuple[float, float, float]:
    """Đảm bảo min_z = 0.0 và căn tâm X/Y cân đối, khớp kích thước mục tiêu."""
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    min_z, max_z = min(zs), max(zs)

    cx = 0.5 * (min_x + max_x)
    cy = 0.5 * (min_y + max_y)
    cur_w = max_x - min_x
    cur_d = max_y - min_y
    cur_h = max_z - min_z

    sx = TARGET_W / cur_w if cur_w > 1e-4 else 1.0
    sy = TARGET_D / cur_d if cur_d > 1e-4 else 1.0
    sz = TARGET_H / cur_h if cur_h > 1e-4 else 1.0

    for v in bm.verts:
        v.co.x = (v.co.x - cx) * sx
        v.co.y = (v.co.y - cy) * sy
        v.co.z = (v.co.z - min_z) * sz

    return TARGET_W, TARGET_D, TARGET_H


def build_model() -> None:
    if HAS_PIL:
        sandstone_p, moss_p = generate_textures()
    else:
        subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
        sandstone_p = os.path.join(HERE, "tex_oasis_wet_sandstone.png")
        moss_p = os.path.join(HERE, "tex_oasis_moss.png")

    clear_scene()
    col = bpy.context.scene.collection

    mat_sandstone = make_mat(
        "mat_oasis_wet_sandstone",
        sandstone_p,
        roughness=0.86,
        tint=(0.86, 0.60, 0.36, 1.0),
    )
    mat_moss = make_mat(
        "mat_oasis_moss",
        moss_p,
        roughness=0.80,
        tint=(0.30, 0.58, 0.22, 1.0),
    )

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    # =========================================================================
    # A. CỤM 5 TẢNG ĐÁ SA THẠCH XẾP TẦNG KHÍT NHAU VEN BỜ (Mặt trước +Y)
    # =========================================================================

    # 1. Khối đá sa thạch phân tầng chính cao ~1.25m (bất đối xứng tự nhiên, góc cạnh vát mạnh)
    ang_main = [0.02, 0.72, 1.56, 2.24, 3.12, 3.84, 4.78, 5.56]
    # Tầng đáy khối chính (0.00 .. 0.48m)
    add_sandstone_tier(
        bm,
        center=(-0.14, -0.26),
        rx=0.68,
        ry=0.56,
        z0=0.00,
        z1=0.48,
        angles=ang_main,
        bot_radii=[1.12, 0.86, 1.10, 0.84, 1.14, 0.92, 1.06, 0.88],
        mid_radii=[1.14, 0.84, 1.06, 0.80, 1.08, 0.88, 1.02, 0.85],
        top_radii=[0.96, 0.76, 0.94, 0.72, 0.98, 0.78, 0.88, 0.76],
        mid_frac=0.56,
        top_shift=(-0.05, -0.05),
        mid_tilt=(0.05, -0.04),
        top_tilt=(0.09, -0.06),
        yaw=0.22,
        bevel=0.022,
        mat_idx=0,
        ground_base=True,
    )
    # Tầng giữa khối chính (0.42 .. 0.90m) - lệch nhẹ về -X/-Y tạo bậc đá lớn hướng +X/+Y
    add_sandstone_tier(
        bm,
        center=(-0.22, -0.34),
        rx=0.52,
        ry=0.42,
        z0=0.42,
        z1=0.90,
        angles=[0.10, 0.92, 1.74, 2.58, 3.30, 4.22, 5.18],
        bot_radii=[1.10, 0.86, 1.08, 0.88, 1.04, 0.82, 0.96],
        mid_radii=[1.12, 0.88, 1.12, 0.84, 1.00, 0.80, 0.94],
        top_radii=[0.88, 0.72, 0.86, 0.68, 0.82, 0.70, 0.78],
        mid_frac=0.60,
        top_shift=(-0.07, -0.05),
        mid_tilt=(0.08, -0.05),
        top_tilt=(0.14, -0.07),
        yaw=-0.16,
        bevel=0.020,
        mat_idx=0,
    )
    # Tầng đỉnh chóp vát sa thạch (0.82 .. 1.24m) - lệch hẳn tạo dáng vách đá tự nhiên
    add_sandstone_tier(
        bm,
        center=(-0.30, -0.40),
        rx=0.33,
        ry=0.28,
        z0=0.82,
        z1=1.23,
        angles=[0.04, 1.08, 2.02, 3.04, 4.02, 5.08],
        bot_radii=[1.08, 0.86, 1.06, 0.90, 1.08, 0.84],
        mid_radii=[1.00, 0.82, 0.98, 0.82, 0.96, 0.78],
        top_radii=[0.74, 0.60, 0.76, 0.64, 0.70, 0.58],
        mid_frac=0.50,
        top_shift=(-0.05, -0.03),
        mid_tilt=(0.10, -0.06),
        top_tilt=(0.22, -0.10),
        yaw=0.34,
        bevel=0.018,
        mat_idx=0,
    )

    # 2. Tảng đá bàn phẳng thấp vươn ra phía trước (+Y, z ~ 0.0..0.41m)
    ang_slab = [0.05, 0.86, 1.48, 2.15, 3.05, 3.72, 4.62, 5.38]
    add_sandstone_tier(
        bm,
        center=(0.10, 0.44),
        rx=0.78,
        ry=0.55,
        z0=0.00,
        z1=0.40,
        angles=ang_slab,
        bot_radii=[1.10, 0.88, 1.12, 0.92, 1.06, 0.86, 1.04, 0.94],
        mid_radii=[1.12, 0.90, 1.14, 0.94, 1.04, 0.88, 1.06, 0.96],
        top_radii=[0.96, 0.80, 0.98, 0.82, 0.94, 0.78, 0.92, 0.84],
        mid_frac=0.64,
        top_shift=(-0.03, -0.03),
        mid_tilt=(0.02, -0.03),
        top_tilt=(0.025, -0.04),
        yaw=-0.12,
        bevel=0.020,
        mat_idx=0,
        ground_base=True,
    )
    # Bậc mũi đá thấp hơn vươn sát mép nước phía trước (+Y)
    add_sandstone_tier(
        bm,
        center=(-0.02, 0.76),
        rx=0.50,
        ry=0.30,
        z0=0.00,
        z1=0.22,
        angles=[0.12, 1.10, 2.08, 3.12, 4.18, 5.26],
        bot_radii=[1.08, 0.90, 1.04, 0.88, 1.02, 0.92],
        mid_radii=[1.06, 0.88, 1.02, 0.86, 1.00, 0.90],
        top_radii=[0.90, 0.78, 0.86, 0.74, 0.84, 0.78],
        mid_frac=0.56,
        top_shift=(0.0, -0.02),
        top_tilt=(0.02, -0.04),
        yaw=0.14,
        bevel=0.016,
        mat_idx=0,
        ground_base=True,
    )

    # 3. Tảng đá phụ ôm chân bên trái (-X, z ~ 0.0..0.72m), lồng khít vào khối chính & tảng bàn
    add_sandstone_tier(
        bm,
        center=(-0.82, -0.02),
        rx=0.46,
        ry=0.52,
        z0=0.00,
        z1=0.44,
        angles=[0.08, 0.92, 1.84, 2.66, 3.48, 4.44, 5.28],
        bot_radii=[1.08, 0.86, 1.10, 0.92, 1.06, 0.84, 0.98],
        mid_radii=[1.06, 0.88, 1.06, 0.90, 1.02, 0.82, 0.96],
        top_radii=[0.90, 0.76, 0.92, 0.78, 0.88, 0.74, 0.82],
        mid_frac=0.58,
        top_shift=(0.06, -0.02),
        mid_tilt=(0.06, 0.02),
        top_tilt=(0.11, 0.03),
        yaw=0.24,
        bevel=0.020,
        mat_idx=0,
        ground_base=True,
    )
    add_sandstone_tier(
        bm,
        center=(-0.70, -0.10),
        rx=0.33,
        ry=0.36,
        z0=0.38,
        z1=0.72,
        angles=[0.04, 1.12, 2.08, 3.18, 4.28, 5.20],
        bot_radii=[1.06, 0.88, 1.08, 0.90, 1.04, 0.86],
        mid_radii=[1.00, 0.84, 1.02, 0.86, 0.98, 0.82],
        top_radii=[0.80, 0.68, 0.82, 0.70, 0.76, 0.66],
        mid_frac=0.54,
        top_shift=(0.07, -0.03),
        top_tilt=(0.15, -0.04),
        yaw=-0.18,
        bevel=0.016,
        mat_idx=0,
    )

    # 4. Tảng đá phụ ôm chân bên phải (+X, z ~ 0.0..0.56m), kéo khít vào cụm trung tâm
    add_sandstone_tier(
        bm,
        center=(0.76, -0.02),
        rx=0.48,
        ry=0.50,
        z0=0.00,
        z1=0.55,
        angles=[0.12, 0.96, 1.88, 2.72, 3.64, 4.56, 5.42],
        bot_radii=[1.12, 0.88, 1.08, 0.90, 1.10, 0.86, 1.02],
        mid_radii=[1.08, 0.86, 1.04, 0.88, 1.06, 0.84, 0.98],
        top_radii=[0.86, 0.70, 0.84, 0.72, 0.86, 0.70, 0.78],
        mid_frac=0.54,
        top_shift=(-0.06, -0.04),
        mid_tilt=(-0.07, -0.03),
        top_tilt=(-0.15, -0.06),
        yaw=-0.26,
        bevel=0.020,
        mat_idx=0,
        ground_base=True,
    )

    # 5. Tảng đá neo góc sau-phải (+X, -Y, z ~ 0.0..0.44m), khóa khít không để hở kẽ trống
    add_sandstone_tier(
        bm,
        center=(0.34, -0.58),
        rx=0.46,
        ry=0.42,
        z0=0.00,
        z1=0.44,
        angles=[0.06, 1.08, 2.16, 3.12, 4.22, 5.26],
        bot_radii=[1.10, 0.88, 1.06, 0.86, 1.12, 0.92],
        mid_radii=[1.06, 0.86, 1.02, 0.84, 1.08, 0.88],
        top_radii=[0.88, 0.72, 0.84, 0.70, 0.88, 0.74],
        mid_frac=0.56,
        top_shift=(-0.04, 0.05),
        top_tilt=(-0.09, 0.08),
        yaw=0.18,
        bevel=0.018,
        mat_idx=0,
        ground_base=True,
    )

    # =========================================================================
    # B. MẢNG RÊU XANH ẨM BÁM TRÊN MẶT BẬC ĐÁ THẤP (nằm gọn trên mặt đá)
    # =========================================================================
    # 1. Rêu mảng chính trên tảng bàn thấp phía trước (gần kẽ ẩm giữa đá chính và đá bàn)
    add_moss_pad(
        bm, uv_layer,
        center=(0.06, 0.28, 0.395),
        rx=0.34, ry=0.22, thickness=0.034,
        slope=(0.025, -0.04), yaw=0.24, seed=31, mat_idx=1,
    )
    # 2. Rêu ven mặt trước-trái tảng bàn thấp (nằm trọn trong lòng mặt đá)
    add_moss_pad(
        bm, uv_layer,
        center=(-0.22, 0.48, 0.382),
        rx=0.22, ry=0.16, thickness=0.028,
        slope=(0.025, -0.04), yaw=-0.32, seed=32, mat_idx=1,
    )
    # 3. Rêu trên bậc mũi đá sát nước (z ~ 0.21m)
    add_moss_pad(
        bm, uv_layer,
        center=(0.02, 0.74, 0.212),
        rx=0.21, ry=0.13, thickness=0.026,
        slope=(0.02, -0.04), yaw=0.15, seed=33, mat_idx=1,
    )
    # 4. Rêu trên bậc vai đá trái (z ~ 0.41m)
    add_moss_pad(
        bm, uv_layer,
        center=(-0.86, 0.06, 0.418),
        rx=0.20, ry=0.18, thickness=0.030,
        slope=(0.11, 0.03), yaw=0.40, seed=34, mat_idx=1,
    )
    # 5. Rêu trên gờ bậc đá phải hướng khe giữa (z ~ 0.47m)
    add_moss_pad(
        bm, uv_layer,
        center=(0.66, 0.04, 0.475),
        rx=0.20, ry=0.17, thickness=0.030,
        slope=(-0.15, -0.06), yaw=-0.36, seed=36, mat_idx=1,
    )
    # 6. Rêu trên gờ thấp phía trước khối chính (z ~ 0.45m)
    add_moss_pad(
        bm, uv_layer,
        center=(0.14, -0.06, 0.460),
        rx=0.19, ry=0.14, thickness=0.028,
        slope=(0.09, -0.06), yaw=-0.12, seed=35, mat_idx=1,
    )

    # =========================================================================
    # C. CÁC CỤM CỎ NƯỚC MỌC KẼ ĐÁ (đậm nét, đọc rõ từ 4 góc)
    # =========================================================================
    # 1. Khe trước-phải giữa tảng bàn thấp & đá phụ phải
    add_water_grass_tuft(
        bm, uv_layer,
        origin=(0.56, 0.34, 0.02),
        n_blades=8, height_range=(0.34, 0.54), spread_r=0.08, lean=0.18, seed=41, mat_idx=1,
    )
    # 2. Khe trước-trái giữa tảng bàn thấp & đá phụ trái
    add_water_grass_tuft(
        bm, uv_layer,
        origin=(-0.48, 0.38, 0.02),
        n_blades=7, height_range=(0.32, 0.50), spread_r=0.07, lean=0.16, seed=42, mat_idx=1,
    )
    # 3. Kẽ rãnh trên mặt đá giữa khối chính và tảng bàn trước
    add_water_grass_tuft(
        bm, uv_layer,
        origin=(0.24, 0.10, 0.36),
        n_blades=6, height_range=(0.25, 0.38), spread_r=0.05, lean=0.13, seed=43, mat_idx=1,
    )
    # 4. Chân đá sát mép nước phía trước-trái
    add_water_grass_tuft(
        bm, uv_layer,
        origin=(-0.34, 0.78, 0.01),
        n_blades=6, height_range=(0.26, 0.38), spread_r=0.06, lean=0.15, seed=44, mat_idx=1,
    )
    # 5. Khe bên phải-sau giữa đá phải và đá neo sau
    add_water_grass_tuft(
        bm, uv_layer,
        origin=(0.68, -0.44, 0.02),
        n_blades=7, height_range=(0.30, 0.46), spread_r=0.07, lean=0.16, seed=45, mat_idx=1,
    )
    # 6. Khe bên trái-sau giữa khối chính và đá phụ trái
    add_water_grass_tuft(
        bm, uv_layer,
        origin=(-0.74, -0.48, 0.02),
        n_blades=6, height_range=(0.28, 0.42), spread_r=0.06, lean=0.14, seed=46, mat_idx=1,
    )

    _, _, final_h = fit_and_ground_mesh(bm)
    apply_sandstone_uv(bm, uv_layer, final_h)

    mesh = bpy.data.meshes.new("OasisShoreRocks_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    mesh.materials.append(mat_sandstone)
    mesh.materials.append(mat_moss)

    obj = bpy.data.objects.new("OasisShoreRocks", mesh)
    col.objects.link(obj)

    blend_path = os.path.join(HERE, "oasis_shore_rocks.blend")
    glb_path = os.path.join(HERE, "oasis_shore_rocks.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print("DONE oasis_shore_rocks ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
