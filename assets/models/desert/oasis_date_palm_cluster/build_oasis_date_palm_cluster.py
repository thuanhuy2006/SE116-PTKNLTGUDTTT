"""
Tạo asset 3D: Oasis Date Palm Cluster (Cụm cọ chà là ốc đảo thân cong + bụi dương xỉ gốc)
Thư mục nguồn: assets/models/desert/oasis_date_palm_cluster/
Đầu ra:
  - tex_date_palm_trunk.png (512x512 vỏ cọ nâu ấm vân đốt ngang + rìa gốc đất ẩm)
  - tex_date_palm_frond.png (512x512 lá cọ xanh tươi ốc đảo gân xương cá)
  - tex_date_fruit.png      (512x512 quả chà là vàng hổ phách – cam chín)
  - oasis_date_palm_cluster.blend
  - oasis_date_palm_cluster.glb
Quy ước: min_z = 0 (Godot min_y = 0), mặt trước hướng Blender +Y (Godot -Z),
          kích thước mục tiêu X ~ 4.40m, Y ~ 4.20m, Z ~ 5.30m.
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

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def _noise_grid(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize(
        (w, h), Image.Resampling.BICUBIC
    )
    return np.asarray(img, dtype=np.float32) / 255.0


def generate_textures() -> tuple[str, str, str]:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")

    S = 512
    u = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]
    v = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]

    # ------------------------------------------------------------------
    # 1. tex_date_palm_trunk.png: vỏ cọ nâu ấm vân đốt ngang + vùng đất ẩm ở đáy (v < 0.14 trong UV = y > 440)
    # ------------------------------------------------------------------
    tn1 = _noise_grid(S, S, 28, 301)
    tn2 = _noise_grid(S, S, 7, 302)
    tn3 = _noise_grid(S, S, 4, 303)

    # Sớ vỏ dọc + vân sẹo đốt ngang lặp theo chiều dọc
    fiber = np.sin(u * 48.0 * math.pi + tn1 * 3.8 + tn2 * 1.4) * 0.5 + 0.5
    ring_phase = (v * 5.0) % 1.0
    # Mỗi đốt: trên sáng vàng nâu (ring_phase ~ 0.15..0.55), dưới khe tối (ring_phase ~ 0.85..1.0)
    ring_shade = np.sin(ring_phase * math.pi) * 0.72 + (1.0 - ring_phase) * 0.28

    tarr = np.zeros((S, S, 3), dtype=np.float32)
    tarr[..., 0] = 0.42 + ring_shade * 0.24 + fiber * 0.08 + (tn2 - 0.5) * 0.07
    tarr[..., 1] = 0.25 + ring_shade * 0.15 + fiber * 0.05 + (tn2 - 0.5) * 0.05
    tarr[..., 2] = 0.12 + ring_shade * 0.07 + fiber * 0.03 + (tn3 - 0.5) * 0.04

    # Vùng đất ẩm & rễ sẫm ấm hơn ở mép dưới ảnh (y = 436..512 => Blender UV v = 0.00..0.15)
    soil_mask = np.clip((v - 0.83) / 0.05, 0.0, 1.0)
    soil_r = 0.46 + (tn1 - 0.5) * 0.10 + (tn3 - 0.5) * 0.06
    soil_g = 0.35 + (tn1 - 0.5) * 0.08 + (tn2 - 0.5) * 0.05
    soil_b = 0.21 + (tn1 - 0.5) * 0.05
    tarr[..., 0] = tarr[..., 0] * (1.0 - soil_mask) + soil_r * soil_mask
    tarr[..., 1] = tarr[..., 1] * (1.0 - soil_mask) + soil_g * soil_mask
    tarr[..., 2] = tarr[..., 2] * (1.0 - soil_mask) + soil_b * soil_mask

    timg = Image.fromarray(np.clip(tarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    td = ImageDraw.Draw(timg, "RGBA")
    # Vẽ rãnh sẹo vỏ ngang & vảy chéo đặc trưng cọ chà là ở vùng thân (y = 0..430)
    band_h = 86
    for bi in range(5):
        y_top = bi * band_h
        y_bot = min(430, y_top + band_h)
        # Khe tối ngăn đốt
        td.line([(0, y_bot - 3), (S, y_bot - 3)], fill=(58, 30, 14, 210), width=6)
        # Viền sáng cạnh gờ sẹo trên
        td.line([(0, y_top + 6), (S, y_top + 6)], fill=(204, 144, 86, 150), width=4)
        # Vảy vát chéo hình thoi giữa đốt
        shift = 42 if bi % 2 else 0
        for x0 in range(-64 + shift, S + 64, 64):
            td.line([(x0, y_top + 10), (x0 + 32, y_bot - 8)], fill=(80, 44, 20, 125), width=3)
            td.line([(x0 + 32, y_top + 10), (x0, y_bot - 8)], fill=(182, 124, 70, 95), width=2)
    # Điểm rêu xanh tươi rải rác trên mô đất ẩm (y = 446..508)
    rng_m = np.random.default_rng(309)
    for _ in range(48):
        mx = int(rng_m.integers(10, S - 10))
        my = int(rng_m.integers(446, S - 8))
        mr = int(rng_m.integers(8, 20))
        td.ellipse([mx - mr, my - mr // 2, mx + mr, my + mr // 2], fill=(76, 132, 48, 125))

    timg = timg.filter(ImageFilter.SMOOTH_MORE)
    trunk_p = os.path.join(OUT_DIR, "tex_date_palm_trunk.png")
    timg.save(trunk_p)

    # ------------------------------------------------------------------
    # 2. tex_date_palm_frond.png: lá cọ xanh tươi ốc đảo có gân xương cá
    #    u = 0.5 là sống lá sáng; tiến ra mép (u -> 0/1) và lên ngọn (v -> 1, y -> 0) chuyển xanh tươi rạng rỡ
    #    Phần đáy ảnh (y > 350 => UV v < 0.32) đậm xanh lục dương xỉ hơn một chút
    # ------------------------------------------------------------------
    fn1 = _noise_grid(S, S, 24, 401)
    fn2 = _noise_grid(S, S, 6, 402)
    dist_spine = np.abs(u - 0.5) * 2.0  # 0 ở giữa, 1 ở rìa
    tip_grad = 1.0 - v                  # 0 ở gốc (y=S), 1 ở ngọn (y=0)

    # Gân xương cá chéo (herringbone pattern)
    herring = np.sin((tip_grad * 18.0 - dist_spine * 9.5) * math.pi) * 0.5 + 0.5

    farr = np.zeros((S, S, 3), dtype=np.float32)
    farr[..., 0] = 0.14 + tip_grad * 0.18 + dist_spine * 0.08 + herring * 0.07 + (fn1 - 0.5) * 0.06
    farr[..., 1] = 0.46 + tip_grad * 0.24 + dist_spine * 0.06 + herring * 0.11 + (fn2 - 0.5) * 0.07
    farr[..., 2] = 0.15 + tip_grad * 0.06 + herring * 0.04 + (fn1 - 0.5) * 0.04

    # Làm xanh thẫm mướt hơn nhẹ ở dải gốc (dành cho bụi dương xỉ & chân tàu lá)
    fern_band = np.clip((v - 0.68) / 0.16, 0.0, 1.0)
    farr[..., 0] = farr[..., 0] * (1.0 - 0.24 * fern_band)
    farr[..., 1] = farr[..., 1] * (1.0 - 0.12 * fern_band)
    farr[..., 2] = farr[..., 2] * (1.0 - 0.14 * fern_band)

    fimg = Image.fromarray(np.clip(farr * 255, 0, 255).astype(np.uint8), mode="RGB")
    fd = ImageDraw.Draw(fimg, "RGBA")
    cx = S // 2
    # Sống lá giữa vàng-lục ấm
    fd.rectangle([cx - 16, 0, cx + 16, S], fill=(142, 206, 80, 210))
    fd.line([(cx, 0), (cx, S)], fill=(192, 236, 114, 235), width=8)
    # Các cặp gân xương cá rõ nét hướng lên ngọn (y giảm dần)
    for y_root in range(S - 12, 16, -24):
        y_tip = max(0, y_root - 135)
        for sgn in (-1, 1):
            x_tip = cx + sgn * 246
            fd.line([(cx + sgn * 8, y_root), (x_tip, y_tip)], fill=(34, 96, 36, 145), width=4)
            fd.line([(cx + sgn * 8, y_root - 4), (x_tip, y_tip - 4)], fill=(166, 224, 94, 130), width=2)

    fimg = fimg.filter(ImageFilter.SMOOTH_MORE)
    frond_p = os.path.join(OUT_DIR, "tex_date_palm_frond.png")
    fimg.save(frond_p)

    # ------------------------------------------------------------------
    # 3. tex_date_fruit.png: vàng hổ phách – cam chín rực rỡ
    # ------------------------------------------------------------------
    dn1 = _noise_grid(S, S, 20, 501)
    dn2 = _noise_grid(S, S, 5, 502)
    # v=0 (y=0) là đầu cuống sẫm nhẹ, giữa là vàng hổ phách sáng, dưới là cam chín đậm
    ripen = v
    highlight = np.exp(-(((u - 0.42) / 0.22) ** 2 + ((v - 0.46) / 0.26) ** 2))
    darr = np.zeros((S, S, 3), dtype=np.float32)
    darr[..., 0] = 0.96 - ripen * 0.08 + highlight * 0.06 + (dn1 - 0.5) * 0.05
    darr[..., 1] = 0.68 - ripen * 0.30 + highlight * 0.20 + (dn2 - 0.5) * 0.06
    darr[..., 2] = 0.12 - ripen * 0.06 + highlight * 0.12 + (dn1 - 0.5) * 0.03

    # Đài quả nâu ấm ở mép trên (y < 36 => UV v > 0.93)
    calyx = np.clip((0.08 - v) / 0.04, 0.0, 1.0)
    darr[..., 0] = darr[..., 0] * (1.0 - calyx) + 0.48 * calyx
    darr[..., 1] = darr[..., 1] * (1.0 - calyx) + 0.28 * calyx
    darr[..., 2] = darr[..., 2] * (1.0 - calyx) + 0.10 * calyx

    dimg = Image.fromarray(np.clip(darr * 255, 0, 255).astype(np.uint8), mode="RGB")
    dd = ImageDraw.Draw(dimg, "RGBA")
    rng_d = np.random.default_rng(509)
    for _ in range(70):
        sx = int(rng_d.integers(12, S - 12))
        sy = int(rng_d.integers(48, S - 12))
        sr = int(rng_d.integers(4, 11))
        dd.ellipse([sx - sr, sy - sr, sx + sr, sy + sr], fill=(255, 224, 108, 70))
    dimg = dimg.filter(ImageFilter.SMOOTH_MORE)
    fruit_p = os.path.join(OUT_DIR, "tex_date_fruit.png")
    dimg.save(fruit_p)

    return trunk_p, frond_p, fruit_p


def ensure_textures() -> tuple[str, str, str]:
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_date_palm_trunk.png"),
        os.path.join(OUT_DIR, "tex_date_palm_frond.png"),
        os.path.join(OUT_DIR, "tex_date_fruit.png"),
    )


def make_mat(name: str, img_path: str, roughness: float = 0.78, tint=(1.0, 1.0, 1.0, 1.0)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(img_path, check_existing=True)
    if not img.packed_file:
        img.pack()
    tx.image = img
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.24
    mat.diffuse_color = tint
    nt.nodes.active = tx
    return mat


# ----------------------------------------------------------------------
# Hình học tham số cho cụm cọ chà là
# ----------------------------------------------------------------------

def bezier_point(p0: Vector, p1: Vector, p2: Vector, p3: Vector, t: float) -> Vector:
    u = 1.0 - t
    return (u ** 3) * p0 + 3.0 * (u ** 2) * t * p1 + 3.0 * u * (t ** 2) * p2 + (t ** 3) * p3


def bezier_tangent(p0: Vector, p1: Vector, p2: Vector, p3: Vector, t: float) -> Vector:
    u = 1.0 - t
    d = 3.0 * (u ** 2) * (p1 - p0) + 6.0 * u * t * (p2 - p1) + 3.0 * (t ** 2) * (p3 - p2)
    return d.normalized() if d.length > 1e-6 else Vector((0.0, 0.0, 1.0))


def sample_bezier_frames(p0: Vector, p1: Vector, p2: Vector, p3: Vector, n_samples: int):
    """Lấy mẫu đường cong Bezier với hệ trục song song không xoắn (Bishop frame)."""
    pts, tangs, normals, binormals = [], [], [], []
    for i in range(n_samples + 1):
        t = i / n_samples
        pts.append(bezier_point(p0, p1, p2, p3, t))
        tangs.append(bezier_tangent(p0, p1, p2, p3, t))

    ref = Vector((1.0, 0.0, 0.0)) if abs(tangs[0].x) < 0.85 else Vector((0.0, 1.0, 0.0))
    n0 = tangs[0].cross(ref).normalized()
    normals.append(n0)
    binormals.append(tangs[0].cross(n0).normalized())

    for i in range(1, n_samples + 1):
        rot = tangs[i - 1].rotation_difference(tangs[i])
        ni = (rot @ normals[i - 1]).normalized()
        ni = (ni - tangs[i] * ni.dot(tangs[i])).normalized()
        normals.append(ni)
        binormals.append(tangs[i].cross(ni).normalized())

    return pts, tangs, normals, binormals


def interp_frame(pts, tangs, normals, binormals, t: float):
    n = len(pts) - 1
    ft = max(0.0, min(1.0, t)) * n
    i0 = min(n - 1, int(math.floor(ft)))
    a = ft - i0
    p = pts[i0].lerp(pts[i0 + 1], a)
    tg = tangs[i0].lerp(tangs[i0 + 1], a).normalized()
    nm = normals[i0].lerp(normals[i0 + 1], a)
    nm = (nm - tg * nm.dot(tg)).normalized()
    bn = tg.cross(nm).normalized()
    return p, tg, nm, bn


def add_ring_verts(bm, center: Vector, nm: Vector, bn: Vector, radius: float, sides: int, phase: float):
    verts = []
    for k in range(sides):
        ang = phase + (2.0 * math.pi * k) / sides
        offset = nm * (math.cos(ang) * radius) + bn * (math.sin(ang) * radius)
        verts.append(bm.verts.new(center + offset))
    return verts


def add_palm_trunk(
    bm,
    uv_layer,
    p0: Vector,
    p1: Vector,
    p2: Vector,
    p3: Vector,
    r_base: float,
    r_top: float,
    n_collars: int,
    sides: int = 8,
    mat_idx: int = 0,
):
    """Dựng thân cọ gồm các đốt sẹo vỏ hình chóp cụt xếp chồng rõ nét."""
    pts, tangs, normals, binormals = sample_bezier_frames(p0, p1, p2, p3, max(40, n_collars * 3))

    def radius_at(t: float) -> float:
        r = r_base * (1.0 - t) + r_top * t
        # Phình nhẹ vùng gốc rễ (t < 0.14) và bầu ngọn nơi mọc cuống lá/quả (t > 0.88)
        if t < 0.14:
            r += 0.045 * ((1.0 - t / 0.14) ** 1.6)
        if t > 0.88:
            r += 0.042 * math.sin(((t - 0.88) / 0.12) * math.pi * 0.65)
        return r

    for i in range(n_collars):
        t0 = i / n_collars
        t1 = (i + 1) / n_collars
        dt = t1 - t0
        t_bot = max(0.0, t0 - dt * 0.14) if i > 0 else 0.0
        t_lip = t0 + dt * 0.85
        t_top = t1

        p_b, _, n_b, b_b = interp_frame(pts, tangs, normals, binormals, t_bot)
        p_l, _, n_l, b_l = interp_frame(pts, tangs, normals, binormals, t_lip)
        p_t, _, n_t, b_t = interp_frame(pts, tangs, normals, binormals, t_top)

        phase = (i % 2) * (math.pi / sides)
        is_crown_cap = i == (n_collars - 1)
        flare = 1.00 if is_crown_cap else (1.18 + 0.04 * math.sin(i * 1.9))
        r_b = radius_at(t_bot) * (1.04 if i == 0 else 0.84)
        r_l = radius_at(t_lip) * flare
        r_t = radius_at(t_top) * (0.62 if is_crown_cap else 0.78)

        ring_b = add_ring_verts(bm, p_b, n_b, b_b, r_b, sides, phase)
        ring_l = add_ring_verts(bm, p_l, n_l, b_l, r_l, sides, phase)
        ring_t = add_ring_verts(bm, p_t, n_t, b_t, r_t, sides, phase)

        v_base = 0.22 + (i % 3) * 0.22
        v_lip = v_base + 0.16
        v_top = v_base + 0.21

        # Nắp đáy đốt
        f_bot = bm.faces.new(list(reversed(ring_b)))
        f_bot.smooth = False
        f_bot.material_index = mat_idx
        for k, lp in enumerate(f_bot.loops):
            ang = (2.0 * math.pi * k) / sides
            lp[uv_layer].uv = (0.5 + 0.15 * math.cos(ang), v_base)

        # Nắp trên đốt (đóng kín từng đốt chóp cụt)
        f_top = bm.faces.new(ring_t)
        f_top.smooth = False
        f_top.material_index = mat_idx
        for k, lp in enumerate(f_top.loops):
            ang = (2.0 * math.pi * k) / sides
            lp[uv_layer].uv = (0.5 + 0.15 * math.cos(ang), v_top)

        for k in range(sides):
            kn = (k + 1) % sides
            u0 = k / sides
            u1 = (k + 1) / sides

            # Mặt xiên loe của đốt chóp cụt
            f1 = bm.faces.new((ring_b[k], ring_b[kn], ring_l[kn], ring_l[k]))
            f1.smooth = False
            f1.material_index = mat_idx
            uvs1 = [(u0, v_base), (u1, v_base), (u1, v_lip), (u0, v_lip)]
            for lp, uv in zip(f1.loops, uvs1):
                lp[uv_layer].uv = uv

            # Gờ vát vai trên bước vào đốt tiếp theo
            f2 = bm.faces.new((ring_l[k], ring_l[kn], ring_t[kn], ring_t[k]))
            f2.smooth = False
            f2.material_index = mat_idx
            uvs2 = [(u0, v_lip), (u1, v_lip), (u1, v_top), (u0, v_top)]
            for lp, uv in zip(f2.loops, uvs2):
                lp[uv_layer].uv = uv


def add_frond(
    bm,
    uv_layer,
    origin: Vector,
    azimuth: float,
    pitch_start: float,
    pitch_end: float,
    length: float,
    roll: float = 0.0,
    n_pairs: int = 6,
    blade_scale: float = 1.0,
    leaflet_len_mul: float = 1.0,
    leaflet_wid_mul: float = 1.0,
    mat_idx: int = 0,
    uv_v_min: float = 0.28,
    uv_v_max: float = 0.98,
    petiole_frac: float = 0.16,
):
    """
    Dựng 1 tàu lá cọ/dương xỉ 3D rõ khối:
    - Sống lá giữa (rachis) tiết diện thoi 3D thuôn dần theo đường cong vòm.
    - Các cặp lá chét 3D gập V có gờ sống giữa và đầu nhọn tách răng lá rõ nét.
    """
    fwd_xy = Vector((math.cos(azimuth), math.sin(azimuth), 0.0))
    side_xy = Vector((-math.sin(azimuth), math.cos(azimuth), 0.0))
    up_world = Vector((0.0, 0.0, 1.0))

    # Áp dụng độ nghiêng xoay ngang nhẹ (roll) quanh trục hướng tàu lá; up_plane luôn hướng +Z lên trên
    side_base = (side_xy * math.cos(roll) + up_world * math.sin(roll)).normalized()
    up_plane = fwd_xy.cross(side_base).normalized()

    # Tích phân đường cong sống lá
    n_spine = max(12, n_pairs * 2 + 2)
    spine_pts = [origin.copy()]
    spine_dirs = []
    ds = length / n_spine
    cur = origin.copy()
    for i in range(n_spine):
        s_mid = (i + 0.5) / n_spine
        ang = pitch_start * ((1.0 - s_mid) ** 1.05) + pitch_end * (s_mid ** 1.20)
        d = (fwd_xy * math.cos(ang) + up_plane * math.sin(ang)).normalized()
        spine_dirs.append(d)
        cur = cur + d * ds
        spine_pts.append(cur.copy())
    spine_dirs.append(spine_dirs[-1].copy())

    def spine_at(s: float):
        fs = max(0.0, min(1.0, s)) * n_spine
        i0 = min(n_spine - 1, int(math.floor(fs)))
        a = fs - i0
        pos = spine_pts[i0].lerp(spine_pts[i0 + 1], a)
        tang = spine_dirs[i0].lerp(spine_dirs[i0 + 1], a).normalized()
        up_loc = tang.cross(side_base).normalized()
        side_loc = up_loc.cross(tang).normalized()
        return pos, tang, side_loc, up_loc

    def _v_uv(s: float) -> float:
        return uv_v_min + (uv_v_max - uv_v_min) * max(0.0, min(1.0, s))

    # 1. Dựng sống lá giữa 3D (tiết diện thoi 4 cạnh)
    r_rings = []
    n_r_steps = n_pairs + 3
    for i in range(n_r_steps):
        s = (i / (n_r_steps - 1)) * 0.94
        pos, _, side_l, up_l = spine_at(s)
        rw = (0.028 * (1.0 - s * 0.72)) * blade_scale
        rh = (0.022 * (1.0 - s * 0.72)) * blade_scale
        v_top = bm.verts.new(pos + up_l * rh)
        v_r = bm.verts.new(pos + side_l * rw)
        v_bot = bm.verts.new(pos - up_l * rh * 0.85)
        v_l = bm.verts.new(pos - side_l * rw)
        r_rings.append((s, [v_top, v_r, v_bot, v_l]))

    # Bịt gốc sống lá
    f_r0 = bm.faces.new(list(reversed(r_rings[0][1])))
    f_r0.smooth = False
    f_r0.material_index = mat_idx
    for lp in f_r0.loops:
        lp[uv_layer].uv = (0.5, uv_v_min)

    for i in range(len(r_rings) - 1):
        s0, rg0 = r_rings[i]
        s1, rg1 = r_rings[i + 1]
        v0, v1 = _v_uv(s0), _v_uv(s1)
        for k in range(4):
            kn = (k + 1) % 4
            f = bm.faces.new((rg0[k], rg1[k], rg1[kn], rg0[kn]))
            f.smooth = False
            f.material_index = mat_idx
            du0 = 0.48 if k in (0, 3) else 0.52
            du1 = 0.48 if kn in (0, 3) else 0.52
            for lp, uv in zip(f.loops, [(du0, v0), (du0, v1), (du1, v1), (du1, v0)]):
                lp[uv_layer].uv = uv

    # Mũi nhọn cuối sống lá (chóp tàu lá)
    tip_pos = spine_pts[-1] + spine_dirs[-1] * (0.14 * blade_scale * leaflet_len_mul)
    v_tip_end = bm.verts.new(tip_pos)
    s_last, rg_last = r_rings[-1]
    v_last = _v_uv(s_last)
    for k in range(4):
        kn = (k + 1) % 4
        ft = bm.faces.new((rg_last[k], v_tip_end, rg_last[kn]))
        ft.smooth = False
        ft.material_index = mat_idx
        for lp, uv in zip(ft.loops, [(0.49, v_last), (0.50, uv_v_max), (0.51, v_last)]):
            lp[uv_layer].uv = uv

    # 2. Dựng các cặp lá chét 3D rõ khối 2 bên sống lá
    def add_leaflet(
        root_p: Vector,
        d_dir: Vector,
        s_wid: Vector,
        u_top: Vector,
        l_len: float,
        half_w: float,
        thick: float,
        sgn: float,
        s_pos: float,
    ):
        # 3 đỉnh ở gốc (tính từ sống lá)
        r_top = bm.verts.new(root_p + u_top * (thick * 0.7))
        r_a = bm.verts.new(root_p + s_wid * (half_w * 0.25) - u_top * (thick * 0.25))
        r_b = bm.verts.new(root_p - s_wid * (half_w * 0.25) - u_top * (thick * 0.25))

        # 3 đỉnh tại đoạn rộng nhất (38% chiều dài lá chét), hơi vồng nhẹ
        mid_p = root_p + d_dir * (l_len * 0.38) + u_top * (l_len * 0.04)
        m_top = bm.verts.new(mid_p + u_top * thick)
        m_a = bm.verts.new(mid_p + s_wid * half_w - u_top * (thick * 0.25))
        m_b = bm.verts.new(mid_p - s_wid * half_w - u_top * (thick * 0.25))

        # Đầu nhọn lá chét hơi rủ nhẹ tự nhiên
        tip_p = root_p + d_dir * l_len - u_top * (l_len * 0.08)
        t_v = bm.verts.new(tip_p)

        v_root_uv = _v_uv(s_pos)
        v_mid_uv = _v_uv(min(1.0, s_pos + 0.06))
        v_tip_uv = _v_uv(min(1.0, s_pos + 0.13))
        u_root_uv = 0.50
        u_mid_uv = 0.50 + sgn * 0.24
        u_tip_uv = 0.50 + sgn * 0.46

        # Bịt gốc lá chét
        fb = bm.faces.new((r_top, r_a, r_b))
        fb.smooth = False
        fb.material_index = mat_idx
        for lp in fb.loops:
            lp[uv_layer].uv = (u_root_uv, v_root_uv)

        # 3 mặt thân lá chét (gốc -> giữa)
        for (a0, a1, b1, b0, uv_tri) in (
            (r_top, m_top, m_a, r_a, [(u_root_uv, v_root_uv), (u_mid_uv, v_mid_uv), (u_mid_uv, max(uv_v_min, v_mid_uv - 0.02)), (u_root_uv, v_root_uv)]),
            (r_b, m_b, m_top, r_top, [(u_root_uv, v_root_uv), (u_mid_uv, min(uv_v_max, v_mid_uv + 0.02)), (u_mid_uv, v_mid_uv), (u_root_uv, v_root_uv)]),
            (r_a, m_a, m_b, r_b, [(u_root_uv, v_root_uv), (u_mid_uv, max(uv_v_min, v_mid_uv - 0.02)), (u_mid_uv, min(uv_v_max, v_mid_uv + 0.02)), (u_root_uv, v_root_uv)]),
        ):
            fq = bm.faces.new((a0, a1, b1, b0))
            fq.smooth = False
            fq.material_index = mat_idx
            for lp, uv in zip(fq.loops, uv_tri):
                lp[uv_layer].uv = uv

        # 3 mặt mũi lá chét (giữa -> ngọn)
        for (c0, c1, c2, uv_tri) in (
            (m_top, t_v, m_a, [(u_mid_uv, v_mid_uv), (u_tip_uv, v_tip_uv), (u_mid_uv, max(uv_v_min, v_mid_uv - 0.02))]),
            (m_b, t_v, m_top, [(u_mid_uv, min(uv_v_max, v_mid_uv + 0.02)), (u_tip_uv, v_tip_uv), (u_mid_uv, v_mid_uv)]),
            (m_a, t_v, m_b, [(u_mid_uv, max(uv_v_min, v_mid_uv - 0.02)), (u_tip_uv, v_tip_uv), (u_mid_uv, min(uv_v_max, v_mid_uv + 0.02))]),
        ):
            ft = bm.faces.new((c0, c1, c2))
            ft.smooth = False
            ft.material_index = mat_idx
            for lp, uv in zip(ft.loops, uv_tri):
                lp[uv_layer].uv = uv

    for j in range(n_pairs):
        t_pair = j / max(1, n_pairs - 1)
        s_j = petiole_frac + t_pair * (0.91 - petiole_frac)
        pos_j, tang_j, side_j, up_j = spine_at(s_j)

        env = math.sin(math.pi * (0.12 + 0.80 * t_pair)) ** 0.72
        l_leaf = (0.33 + 0.18 * env) * blade_scale * leaflet_len_mul
        w_half = (0.052 + 0.032 * env) * blade_scale * leaflet_wid_mul
        thick = 0.016 * blade_scale

        # Xoay vếnh chữ V lên trên và vươn xiên về phía ngọn tàu lá
        fwd_sweep = 0.62 + 0.42 * t_pair
        v_up_lift = 0.36 * (1.0 - 0.55 * t_pair)

        for sgn in (-1.0, 1.0):
            # Lệch so le rất nhẹ 2 bên cho tự nhiên
            pos_off = pos_j + tang_j * (0.012 * sgn) + side_j * (sgn * 0.014 * blade_scale)
            d_raw = side_j * sgn + tang_j * fwd_sweep + up_j * v_up_lift
            d_dir = d_raw.normalized()
            s_wid = up_j.cross(d_dir).normalized()
            u_top = d_dir.cross(s_wid).normalized()
            add_leaflet(pos_off, d_dir, s_wid, u_top, l_leaf, w_half, thick, sgn, s_j)


def add_palm_canopy(
    bm,
    uv_layer,
    crown_pos: Vector,
    crown_dir: Vector,
    n_outer: int,
    n_inner: int,
    outer_len: float,
    inner_len: float,
    blade_scale: float,
    az_offset: float,
    seed: int,
    mat_idx: int = 0,
):
    """Tạo vòm tán lá cọ 2 tầng (tàu ngoài xòe rủ + tàu trong vươn cao) và chồi ngọn giữa."""
    rng = np.random.default_rng(seed)
    c_base = crown_pos - crown_dir * 0.05

    # Tầng ngoài: xòe rộng cong rủ duyên dáng
    for i in range(n_outer):
        az = az_offset + (2.0 * math.pi * i) / n_outer + float(rng.uniform(-0.08, 0.08))
        plen = outer_len * float(rng.uniform(0.94, 1.06))
        p_start = float(rng.uniform(0.64, 0.80))
        p_end = float(rng.uniform(-0.62, -0.44))
        roll = float(rng.uniform(-0.14, 0.14))
        orig = c_base + Vector((math.cos(az), math.sin(az), 0.0)) * (0.05 * blade_scale)
        add_frond(
            bm,
            uv_layer,
            origin=orig,
            azimuth=az,
            pitch_start=p_start,
            pitch_end=p_end,
            length=plen,
            roll=roll,
            n_pairs=6,
            blade_scale=blade_scale,
            leaflet_len_mul=1.0,
            leaflet_wid_mul=1.0,
            mat_idx=mat_idx,
            uv_v_min=0.34,
            uv_v_max=0.98,
            petiole_frac=0.12,
        )

    # Tầng trong: vươn cao hơn tạo dáng vương miện và phủ kín đỉnh thân
    for i in range(n_inner):
        az = az_offset + (math.pi / n_outer) + (2.0 * math.pi * i) / n_inner + float(rng.uniform(-0.10, 0.10))
        plen = inner_len * float(rng.uniform(0.94, 1.06))
        p_start = float(rng.uniform(1.06, 1.24))
        p_end = float(rng.uniform(-0.18, 0.04))
        roll = float(rng.uniform(-0.12, 0.12))
        orig = crown_pos + Vector((math.cos(az), math.sin(az), 0.0)) * (0.02 * blade_scale)
        add_frond(
            bm,
            uv_layer,
            origin=orig,
            azimuth=az,
            pitch_start=p_start,
            pitch_end=p_end,
            length=plen,
            roll=roll,
            n_pairs=5,
            blade_scale=blade_scale * 0.92,
            leaflet_len_mul=0.94,
            leaflet_wid_mul=0.98,
            mat_idx=mat_idx,
            uv_v_min=0.38,
            uv_v_max=1.00,
            petiole_frac=0.10,
        )

    # 4 chồi lá non dựng đứng giữa tâm tán (che kín lõi đỉnh khi nhìn từ trên xuống)
    for i in range(4):
        az = az_offset + i * (math.pi * 0.5) + 0.35
        add_frond(
            bm,
            uv_layer,
            origin=crown_pos + Vector((0.0, 0.0, 0.01)),
            azimuth=az,
            pitch_start=1.34,
            pitch_end=0.68,
            length=inner_len * 0.48,
            roll=0.0,
            n_pairs=3,
            blade_scale=blade_scale * 0.76,
            leaflet_len_mul=0.80,
            leaflet_wid_mul=0.95,
            mat_idx=mat_idx,
            uv_v_min=0.45,
            uv_v_max=1.00,
            petiole_frac=0.08,
        )


def add_date_cluster(
    bm_fruit,
    uv_fruit,
    bm_stalk,
    uv_stalk,
    crown_pos: Vector,
    azimuth: float,
    reach: float,
    drop: float,
    n_dates: int,
    scale: float,
    seed: int,
    mat_fruit_idx: int = 0,
    mat_stalk_idx: int = 0,
):
    """Dựng 1 chùm quả chà là vàng cam rực rỡ gồm cuống chùm cong và cụm quả thuôn."""
    rng = np.random.default_rng(seed)
    dir_xy = Vector((math.cos(azimuth), math.sin(azimuth), 0.0))

    s0 = crown_pos + Vector((0.0, 0.0, -0.10 * scale)) + dir_xy * (0.09 * scale)
    s1 = s0 + dir_xy * (reach * 0.65) + Vector((0.0, 0.0, -drop * 0.18))
    s2 = s0 + dir_xy * (reach * 1.02) + Vector((0.0, 0.0, -drop * 0.62))
    s3 = s0 + dir_xy * (reach * 0.96) + Vector((0.0, 0.0, -drop))

    # Cuống chùm quả cong (4 đoạn trụ mảnh)
    pts, tangs, normals, binormals = sample_bezier_frames(s0, s1, s2, s3, 8)
    prev_ring = None
    for idx in range(5):
        t = idx / 4.0
        p, _, nm, bn = interp_frame(pts, tangs, normals, binormals, t)
        rad = 0.022 * scale * (1.0 - 0.35 * t)
        ring = add_ring_verts(bm_stalk, p, nm, bn, rad, 5, 0.0)
        if prev_ring is not None:
            for k in range(5):
                kn = (k + 1) % 5
                f = bm_stalk.faces.new((prev_ring[k], prev_ring[kn], ring[kn], ring[k]))
                f.smooth = False
                f.material_index = mat_stalk_idx
                for lp in f.loops:
                    lp[uv_stalk].uv = (0.5, 0.45)
        else:
            f0 = bm_stalk.faces.new(list(reversed(ring)))
            f0.smooth = False
            f0.material_index = mat_stalk_idx
            for lp in f0.loops:
                lp[uv_stalk].uv = (0.5, 0.45)
        prev_ring = ring
    ft_end = bm_stalk.faces.new(prev_ring)
    ft_end.smooth = False
    ft_end.material_index = mat_stalk_idx
    for lp in ft_end.loops:
        lp[uv_stalk].uv = (0.5, 0.45)

    # Cụm quả chà là rủ xuống từ nửa cuối cuống
    for i in range(n_dates):
        tier = i / max(1, n_dates - 1)
        t_attach = 0.48 + tier * 0.50
        anchor = bezier_point(s0, s1, s2, s3, t_attach)
        ang = i * 2.39996  # góc vàng phân bố đều tự nhiên
        rad_spread = (0.045 + 0.075 * math.sin(math.pi * (0.2 + 0.7 * tier))) * scale
        off_xy = Vector((math.cos(ang), math.sin(ang), 0.0)) * rad_spread
        drop_z = -float(rng.uniform(0.05, 0.13)) * scale
        fruit_center = anchor + off_xy + Vector((0.0, 0.0, drop_z))

        # Quả chà là hình bầu dục 6 cạnh x 4 vòng
        ret = bmesh.ops.create_uvsphere(bm_fruit, u_segments=6, v_segments=4, radius=1.0)
        vs = ret["verts"]
        rx = 0.044 * scale * float(rng.uniform(0.90, 1.12))
        rz = 0.074 * scale * float(rng.uniform(0.92, 1.14))
        tilt_x = float(rng.uniform(-0.22, 0.22))
        tilt_y = float(rng.uniform(-0.22, 0.22))
        xf = (
            Matrix.Translation(fruit_center)
            @ Matrix.Rotation(tilt_x, 4, "X")
            @ Matrix.Rotation(tilt_y, 4, "Y")
            @ Matrix.Diagonal((rx, rx, rz, 1.0))
        )
        bmesh.ops.transform(bm_fruit, matrix=xf, verts=vs)
        faces_f = list({f for v in vs for f in v.link_faces})
        z_min = min(v.co.z for v in vs)
        z_span = max(0.01, max(v.co.z for v in vs) - z_min)
        for f in faces_f:
            f.smooth = False
            f.material_index = mat_fruit_idx
            for lp in f.loops:
                co = lp.vert.co
                u_f = 0.5 + ((co.x - fruit_center.x) / max(0.01, rx)) * 0.35
                v_f = max(0.02, min(0.98, (co.z - z_min) / z_span))
                lp[uv_fruit].uv = (u_f, v_f)


def add_mound_and_roots(bm, uv_layer, root_targets: list[tuple[Vector, float]], mat_idx: int = 0):
    """Dựng bệ đất ẩm ốc đảo ở gốc (z = 0.00..0.28m) + rễ nổi bám quanh gốc."""
    segs = 16
    # Các vòng đồng tâm từ đáy phẳng z = 0.0 lên đỉnh 0.28m
    rings_spec = [
        (0.88, 0.00, 0.04),
        (0.70, 0.14, 0.07),
        (0.48, 0.24, 0.10),
        (0.28, 0.28, 0.13),
    ]
    rings = []
    for r_base, z_h, v_uv in rings_spec:
        ring = []
        for k in range(segs):
            a = (2.0 * math.pi * k) / segs
            wobble = 1.0 + 0.10 * math.sin(a * 3.0 + 0.6) + 0.06 * math.cos(a * 5.0)
            rad = r_base * wobble
            # Kéo nhẹ mô đất theo hướng 3 gốc cọ
            px = math.cos(a) * rad * 1.02
            py = math.sin(a) * rad * 0.98 - 0.03
            ring.append((bm.verts.new((px, py, z_h)), v_uv))
        rings.append(ring)

    # Đáy phẳng chạm đất hoàn toàn ở z = 0.0
    bot_c = bm.verts.new((0.0, -0.03, 0.00))
    top_c = bm.verts.new((0.0, -0.02, 0.29))
    for k in range(segs):
        kn = (k + 1) % segs
        f_bot = bm.faces.new((bot_c, rings[0][kn][0], rings[0][k][0]))
        f_bot.smooth = False
        f_bot.material_index = mat_idx
        for lp in f_bot.loops:
            lp[uv_layer].uv = (0.5, 0.04)

        f_top = bm.faces.new((top_c, rings[-1][k][0], rings[-1][kn][0]))
        f_top.smooth = False
        f_top.material_index = mat_idx
        for lp in f_top.loops:
            lp[uv_layer].uv = (0.5, 0.13)

    for ri in range(len(rings) - 1):
        rg0 = rings[ri]
        rg1 = rings[ri + 1]
        for k in range(segs):
            kn = (k + 1) % segs
            f = bm.faces.new((rg0[k][0], rg0[kn][0], rg1[kn][0], rg1[k][0]))
            f.smooth = False
            f.material_index = mat_idx
            u0, u1 = k / segs, (k + 1) / segs
            v0, v1 = rg0[k][1], rg1[k][1]
            for lp, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                lp[uv_layer].uv = uv

    # 6 rễ bạnh nổi tỏa từ gốc 3 thân cọ cắm xuống mép mô đất (z >= 0.0)
    root_angles = [0.45, 1.35, 2.55, 3.45, 4.35, 5.25]
    for idx, ang in enumerate(root_angles):
        base_pt, rad_t = root_targets[idx % len(root_targets)]
        dir_xy = Vector((math.cos(ang), math.sin(ang), 0.0))
        rp0 = Vector((base_pt.x, base_pt.y, 0.26)) + dir_xy * (rad_t * 0.65)
        rp1 = Vector((base_pt.x, base_pt.y, 0.21)) + dir_xy * (rad_t + 0.24)
        rp2 = Vector((base_pt.x, base_pt.y, 0.11)) + dir_xy * (rad_t + 0.48)
        rp3 = Vector((base_pt.x, base_pt.y, 0.00)) + dir_xy * (rad_t + 0.68)
        pts, tangs, normals, binormals = sample_bezier_frames(rp0, rp1, rp2, rp3, 8)
        prev_rg = None
        for st in range(4):
            t = st / 3.0
            p, _, nm, bn = interp_frame(pts, tangs, normals, binormals, t)
            p.z = max(0.0, p.z)
            rr = 0.095 * (1.0 - 0.55 * t)
            rg = []
            for kk in range(5):
                a_k = (2.0 * math.pi * kk) / 5
                v_pos = p + nm * (math.cos(a_k) * rr) + bn * (math.sin(a_k) * rr)
                v_pos.z = max(0.0, v_pos.z)
                rg.append(bm.verts.new(v_pos))
            if prev_rg is not None:
                for kk in range(5):
                    kkn = (kk + 1) % 5
                    f = bm.faces.new((prev_rg[kk], prev_rg[kkn], rg[kkn], rg[kk]))
                    f.smooth = False
                    f.material_index = mat_idx
                    v_lo = 0.13 - t * 0.09
                    for lp in f.loops:
                        lp[uv_layer].uv = (kk / 5.0, v_lo)
            prev_rg = rg
        f_end = bm.faces.new(prev_rg)
        f_end.smooth = False
        f_end.material_index = mat_idx
        for lp in f_end.loops:
            lp[uv_layer].uv = (0.5, 0.04)


def add_base_ferns(bm, uv_layer, mat_idx: int = 0):
    """Dựng vòng bụi dương xỉ xanh mướt ôm quanh gốc (12 tàu ngoài + 8 tàu trong)."""
    rng = np.random.default_rng(701)

    # Vòng ngoài: 12 tàu dương xỉ xòe rộng quanh mô đất
    n_outer = 12
    for i in range(n_outer):
        az = (2.0 * math.pi * i) / n_outer + float(rng.uniform(-0.10, 0.10))
        r_orig = float(rng.uniform(0.36, 0.48))
        z_orig = float(rng.uniform(0.18, 0.24))
        orig = Vector((math.cos(az) * r_orig, math.sin(az) * r_orig - 0.02, z_orig))
        flen = float(rng.uniform(0.70, 0.90))
        p_start = float(rng.uniform(0.62, 0.86))
        p_end = float(rng.uniform(-0.24, -0.05))
        roll = float(rng.uniform(-0.16, 0.16))
        add_frond(
            bm,
            uv_layer,
            origin=orig,
            azimuth=az,
            pitch_start=p_start,
            pitch_end=p_end,
            length=flen,
            roll=roll,
            n_pairs=5,
            blade_scale=0.68,
            leaflet_len_mul=0.92,
            leaflet_wid_mul=1.24,
            mat_idx=mat_idx,
            uv_v_min=0.04,
            uv_v_max=0.38,
            petiole_frac=0.12,
        )

    # Vòng trong: 8 tàu dương xỉ non dựng cao hơn ôm sát chân 3 thân cọ
    n_inner = 8
    for i in range(n_inner):
        az = (math.pi / n_outer) + (2.0 * math.pi * i) / n_inner + float(rng.uniform(-0.12, 0.12))
        r_orig = float(rng.uniform(0.22, 0.34))
        z_orig = float(rng.uniform(0.22, 0.27))
        orig = Vector((math.cos(az) * r_orig, math.sin(az) * r_orig - 0.02, z_orig))
        flen = float(rng.uniform(0.50, 0.68))
        p_start = float(rng.uniform(1.04, 1.24))
        p_end = float(rng.uniform(0.16, 0.40))
        roll = float(rng.uniform(-0.15, 0.15))
        add_frond(
            bm,
            uv_layer,
            origin=orig,
            azimuth=az,
            pitch_start=p_start,
            pitch_end=p_end,
            length=flen,
            roll=roll,
            n_pairs=4,
            blade_scale=0.58,
            leaflet_len_mul=0.88,
            leaflet_wid_mul=1.22,
            mat_idx=mat_idx,
            uv_v_min=0.06,
            uv_v_max=0.42,
            petiole_frac=0.10,
        )


def finalize_bmesh_object(name: str, bm, mats: list, col):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = False
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    return obj


def build_model() -> None:
    trunk_p, frond_p, fruit_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    # Vật liệu chuẩn Blender 5.2
    mat_trunk = make_mat("mat_date_palm_trunk", trunk_p, roughness=0.86, tint=(0.56, 0.34, 0.18, 1.0))
    mat_mound = make_mat("mat_oasis_mound", trunk_p, roughness=0.92, tint=(0.30, 0.24, 0.14, 1.0))
    mat_frond = make_mat("mat_date_palm_frond", frond_p, roughness=0.72, tint=(0.28, 0.68, 0.26, 1.0))
    mat_fern = make_mat("mat_oasis_fern", frond_p, roughness=0.76, tint=(0.18, 0.56, 0.22, 1.0))
    mat_fruit = make_mat("mat_date_fruit", fruit_p, roughness=0.52, tint=(0.95, 0.56, 0.12, 1.0))

    # Thông số đường cong 3 thân cọ chà là mọc chung từ bệ gốc (uốn cong S-curve duyên dáng)
    # 1) Thân chính cao ~4.8m uốn cong duyên dáng về phía trước-phải (+X, +Y)
    main_curve = (
        Vector((0.12, 0.08, 0.07)),
        Vector((0.20, 0.18, 1.45)),
        Vector((1.22, 1.02, 3.12)),
        Vector((0.92, 0.78, 4.74)),
    )
    # 2) Thân trung cao ~3.8m nghiêng sang trái (-X)
    med_curve = (
        Vector((-0.14, 0.04, 0.07)),
        Vector((-0.24, 0.06, 1.20)),
        Vector((-1.14, 0.20, 2.58)),
        Vector((-0.94, 0.16, 3.76)),
    )
    # 3) Cây cọ non cao ~2.2m ở phía sau (-Y)
    young_curve = (
        Vector((-0.02, -0.16, 0.07)),
        Vector((-0.05, -0.30, 0.72)),
        Vector((-0.14, -1.04, 1.48)),
        Vector((-0.12, -0.92, 2.12)),
    )

    # 1. Thân cây với đốt sẹo vỏ chóp cụt xếp chồng
    bm_trunks = bmesh.new()
    uv_trunks = bm_trunks.loops.layers.uv.verify()
    add_palm_trunk(bm_trunks, uv_trunks, *main_curve, r_base=0.22, r_top=0.14, n_collars=22, sides=8, mat_idx=0)
    add_palm_trunk(bm_trunks, uv_trunks, *med_curve, r_base=0.18, r_top=0.12, n_collars=17, sides=8, mat_idx=0)
    add_palm_trunk(bm_trunks, uv_trunks, *young_curve, r_base=0.14, r_top=0.10, n_collars=10, sides=7, mat_idx=0)
    finalize_bmesh_object("DatePalmTrunks", bm_trunks, [mat_trunk], col)

    # 2. Bệ rễ & mô đất ẩm ở gốc (z = 0.0..0.28m)
    bm_mound = bmesh.new()
    uv_mound = bm_mound.loops.layers.uv.verify()
    add_mound_and_roots(
        bm_mound,
        uv_mound,
        root_targets=[
            (main_curve[0], 0.22),
            (med_curve[0], 0.18),
            (young_curve[0], 0.14),
        ],
        mat_idx=0,
    )
    finalize_bmesh_object("OasisRootMound", bm_mound, [mat_mound], col)

    # 3. Bụi dương xỉ xanh mướt ôm quanh gốc
    bm_ferns = bmesh.new()
    uv_ferns = bm_ferns.loops.layers.uv.verify()
    add_base_ferns(bm_ferns, uv_ferns, mat_idx=0)
    finalize_bmesh_object("OasisBaseFerns", bm_ferns, [mat_fern], col)

    # 4. Tán lá cọ 3D xòe rộng trên đỉnh cả 3 thân
    bm_canopy = bmesh.new()
    uv_canopy = bm_canopy.loops.layers.uv.verify()
    main_crown_dir = bezier_tangent(*main_curve, 1.0)
    med_crown_dir = bezier_tangent(*med_curve, 1.0)
    young_crown_dir = bezier_tangent(*young_curve, 1.0)

    add_palm_canopy(
        bm_canopy,
        uv_canopy,
        crown_pos=main_curve[3],
        crown_dir=main_crown_dir,
        n_outer=9,
        n_inner=5,
        outer_len=1.34,
        inner_len=1.02,
        blade_scale=1.00,
        az_offset=0.22,
        seed=801,
        mat_idx=0,
    )
    add_palm_canopy(
        bm_canopy,
        uv_canopy,
        crown_pos=med_curve[3],
        crown_dir=med_crown_dir,
        n_outer=7,
        n_inner=4,
        outer_len=1.14,
        inner_len=0.88,
        blade_scale=0.86,
        az_offset=0.55,
        seed=802,
        mat_idx=0,
    )
    add_palm_canopy(
        bm_canopy,
        uv_canopy,
        crown_pos=young_curve[3],
        crown_dir=young_crown_dir,
        n_outer=6,
        n_inner=3,
        outer_len=0.92,
        inner_len=0.70,
        blade_scale=0.72,
        az_offset=0.15,
        seed=803,
        mat_idx=0,
    )
    finalize_bmesh_object("DatePalmCanopies", bm_canopy, [mat_frond], col)

    # 5. 3 chùm quả chà là vàng cam rực rỡ treo dưới vòm tán của 2 cây lớn
    bm_fruits = bmesh.new()
    uv_fruits = bm_fruits.loops.layers.uv.verify()
    bm_stalks = bmesh.new()
    uv_stalks = bm_stalks.loops.layers.uv.verify()

    # 2 chùm trên cây chính (rủ hướng trước-trái và trước-phải để nhìn rõ dưới tán)
    add_date_cluster(
        bm_fruits, uv_fruits, bm_stalks, uv_stalks,
        crown_pos=main_curve[3], azimuth=math.radians(122.0),
        reach=0.34, drop=0.48, n_dates=14, scale=1.05, seed=901,
    )
    add_date_cluster(
        bm_fruits, uv_fruits, bm_stalks, uv_stalks,
        crown_pos=main_curve[3], azimuth=math.radians(24.0),
        reach=0.32, drop=0.45, n_dates=13, scale=0.98, seed=902,
    )
    # 1 chùm trên cây trung (rủ hướng trước-phải về phía khoảng trống trung tâm)
    add_date_cluster(
        bm_fruits, uv_fruits, bm_stalks, uv_stalks,
        crown_pos=med_curve[3], azimuth=math.radians(58.0),
        reach=0.29, drop=0.42, n_dates=12, scale=0.90, seed=903,
    )

    finalize_bmesh_object("DateFruitClusters", bm_fruits, [mat_fruit], col)
    finalize_bmesh_object("DateFruitStalks", bm_stalks, [mat_trunk], col)

    # Báo cáo bounding box trước khi lưu
    bpy.context.view_layer.update()
    lo = Vector((math.inf, math.inf, math.inf))
    hi = Vector((-math.inf, -math.inf, -math.inf))
    total_tris = 0
    for ob in col.objects:
        if ob.type == "MESH":
            for v in ob.data.vertices:
                w = ob.matrix_world @ v.co
                lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
                hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
            total_tris += sum(len(p.vertices) - 2 for p in ob.data.polygons)
    sz = hi - lo
    print(f"BBOX size=({sz.x:.3f}, {sz.y:.3f}, {sz.z:.3f}) min_z={lo.z:.4f} tris={total_tris}")

    blend_path = os.path.join(OUT_DIR, "oasis_date_palm_cluster.blend")
    glb_path = os.path.join(OUT_DIR, "oasis_date_palm_cluster.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print("DONE oasis_date_palm_cluster ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
