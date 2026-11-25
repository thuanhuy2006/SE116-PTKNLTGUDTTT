"""
Tạo asset 3D: Oasis Floating Plank (Tấm ván / bè gỗ nhỏ ghép dây thừng – Bàn đạp Parkour)
Thư mục nguồn: assets/models/desert/oasis_floating_plank/
Đầu ra:
  - tex_plank_wood.png (512x512 thớ gỗ phơi nắng sa mạc có đinh gỗ và vệt nước)
  - tex_plank_log_rope.png (512x512 gỗ tròn sẫm màu + mặt cắt đầu gỗ + dây thừng gai)
  - oasis_floating_plank.blend, oasis_floating_plank.glb
Kích thước chuẩn: ~1.50m (X rộng) x ~0.44m (Z cao Blender / Y cao Godot, min_z=0.0) x ~2.40m (Y dài Blender / Z dài Godot).
Mặt trước hướng +Y trong Blender (-Z trong Godot).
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


def _draw_wood_peg(draw: ImageDraw.ImageDraw, cx: int, cy: int, r: int = 7) -> None:
    draw.ellipse([cx - r - 2, cy - r - 2, cx + r + 2, cy + r + 2], fill=(64, 41, 23, 225))
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(108, 72, 40, 255))
    draw.arc([cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1], start=200, end=340, fill=(154, 110, 66, 200), width=2)


def generate_textures() -> tuple[str, str]:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")

    S = 512

    # -------------------------------------------------------------------------
    # 1. tex_plank_wood.png (512x512): 2 dải ván gỗ sa mạc phơi nắng + đinh gỗ + vệt nước
    #    - Dải trên (PIL y: 0..255 -> Blender v: 0.50..1.00)
    #    - Dải dưới (PIL y: 256..511 -> Blender v: 0.00..0.50)
    # -------------------------------------------------------------------------
    u = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]
    v = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]

    n1 = _noise_grid(S, S, 28, 901)
    n2 = _noise_grid(S, S, 6, 902)
    n3 = _noise_grid(S, S, 48, 903)

    # Thớ gỗ chạy ngang theo U
    grain_a = np.sin(v * 44.0 * math.pi + n1 * 4.5 + np.sin(u * 6.0 * math.pi) * 0.9) * 0.5 + 0.5
    grain_b = np.sin(v * 38.0 * math.pi + n3 * 5.0 + np.cos(u * 5.0 * math.pi) * 1.1) * 0.5 + 0.5

    parr = np.zeros((S, S, 3), dtype=np.float32)
    is_top = (np.arange(S)[:, None] < 256)
    grain = np.where(is_top, grain_a, grain_b)

    # Tông gỗ cedar phơi nắng ấm áp
    base_r = np.where(is_top, 0.68, 0.63)
    base_g = np.where(is_top, 0.49, 0.45)
    base_b = np.where(is_top, 0.29, 0.26)

    parr[..., 0] = base_r + grain * 0.13 + (n2 - 0.5) * 0.06
    parr[..., 1] = base_g + grain * 0.10 + (n2 - 0.5) * 0.05
    parr[..., 2] = base_b + grain * 0.07 + (n2 - 0.5) * 0.04

    # Vệt nước thấm ở hai đầu ván (u gần 0 và 1) + rìa dưới mỗi dải (mép ván)
    v_local = np.where(is_top, np.arange(S)[:, None] / 256.0, (np.arange(S)[:, None] - 256.0) / 256.0)
    end_wet = np.clip(1.0 - np.minimum(u, 1.0 - u) / (0.16 + 0.05 * n1), 0.0, 1.0)
    edge_wet = np.clip((v_local - 0.72) / 0.28 + (n1 - 0.5) * 0.18, 0.0, 1.0)
    stain = np.maximum(end_wet * 0.85, edge_wet * 0.95)
    # Viền ngấn nước hơi sẫm
    tide_ring = np.exp(-((stain - 0.35) ** 2) / 0.012) * 0.12

    parr[..., 0] *= (1.0 - stain * 0.26 - tide_ring)
    parr[..., 1] *= (1.0 - stain * 0.24 - tide_ring)
    parr[..., 2] *= (1.0 - stain * 0.20 - tide_ring * 0.8)

    pimg = Image.fromarray(np.clip(parr * 255, 0, 255).astype(np.uint8), mode="RGB")
    pd = ImageDraw.Draw(pimg, "RGBA")

    # Khe rãnh tách nhẹ và vết nứt khô sa mạc chạy theo thớ
    pd.line([(0, 256), (S, 256)], fill=(68, 44, 24, 220), width=4)
    cracks = [
        [(22, 62), (140, 58), (210, 64)],
        [(310, 128), (430, 124), (496, 130)],
        [(48, 344), (176, 350), (264, 346)],
        [(286, 408), (410, 404), (488, 412)],
    ]
    for pts in cracks:
        pd.line(pts, fill=(84, 54, 29, 165), width=2)

    # Đinh gỗ (wooden dowels) đặt khớp vị trí gác lên 2 phao gỗ (u ~ 0.175 và u ~ 0.825)
    for px in (90, 422):
        for py in (64, 146, 320, 402):
            _draw_wood_peg(pd, px, py, r=7)

    plank_p = os.path.join(HERE, "tex_plank_wood.png")
    pimg.save(plank_p)

    # -------------------------------------------------------------------------
    # 2. tex_plank_log_rope.png (512x512):
    #    - Nửa trên (PIL y: 0..255 -> Blender v: 0.50..1.00): Vỏ gỗ tròn sẫm màu
    #    - Góc dưới trái (PIL x: 0..255, y: 256..511 -> UV u: 0..0.5, v: 0..0.5): Mặt cắt đầu gỗ
    #    - Góc dưới phải (PIL x: 256..511, y: 256..511 -> UV u: 0.5..1, v: 0..0.5): Dây thừng gai bện
    # -------------------------------------------------------------------------
    larr = np.zeros((S, S, 3), dtype=np.float32)

    ln1 = _noise_grid(S, S, 22, 911)
    ln2 = _noise_grid(S, S, 5, 912)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)

    # (A) Vỏ gỗ tròn sẫm màu (vùng trên: y < 256)
    bark_ridge = np.sin(v * 58.0 * math.pi + ln1 * 5.2 + np.sin(u * 4.0 * math.pi) * 0.7) * 0.5 + 0.5
    peeled_streak = np.clip(np.sin(v * 14.0 * math.pi + ln1 * 3.5) * 0.5 + 0.5, 0.0, 1.0)
    bark_r = 0.41 + bark_ridge * 0.11 + peeled_streak * 0.09 + (ln2 - 0.5) * 0.06
    bark_g = 0.27 + bark_ridge * 0.08 + peeled_streak * 0.07 + (ln2 - 0.5) * 0.05
    bark_b = 0.15 + bark_ridge * 0.05 + peeled_streak * 0.04 + (ln2 - 0.5) * 0.03

    # (B) Mặt cắt đầu gỗ đồng tâm (tâm tại x=128, y=384)
    dx = xx - 128.0
    dy = yy - 384.0
    rad = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    rings = np.sin(rad * 0.44 + ln1 * 3.0 + np.sin(ang * 3.0) * 0.6) * 0.5 + 0.5
    in_heart = rad < 94.0
    cut_r = np.where(in_heart, 0.64 + rings * 0.12 + (ln2 - 0.5) * 0.05 - rad * 0.0012, 0.32 + (ln2 - 0.5) * 0.04)
    cut_g = np.where(in_heart, 0.46 + rings * 0.09 + (ln2 - 0.5) * 0.04 - rad * 0.0010, 0.20 + (ln2 - 0.5) * 0.03)
    cut_b = np.where(in_heart, 0.26 + rings * 0.06 + (ln2 - 0.5) * 0.03 - rad * 0.0007, 0.11 + (ln2 - 0.5) * 0.02)

    # (C) Dây thừng gai bện (x >= 256, y >= 256)
    braid = (
        np.sin(xx * 0.30 + yy * 0.18 + ln2 * 1.2) * 0.55
        + np.sin(xx * 0.30 - yy * 0.18 + ln2 * 1.0) * 0.22
    )
    rope_val = np.clip(0.88 + braid * 0.18 + (ln2 - 0.5) * 0.09, 0.50, 1.15)
    rope_r = 0.75 * rope_val
    rope_g = 0.60 * rope_val
    rope_b = 0.36 * rope_val

    top_mask = yy < 256.0
    bl_mask = (yy >= 256.0) & (xx < 256.0)

    larr[..., 0] = np.where(top_mask, bark_r, np.where(bl_mask, cut_r, rope_r))
    larr[..., 1] = np.where(top_mask, bark_g, np.where(bl_mask, cut_g, rope_g))
    larr[..., 2] = np.where(top_mask, bark_b, np.where(bl_mask, cut_b, rope_b))

    limg = Image.fromarray(np.clip(larr * 255, 0, 255).astype(np.uint8), mode="RGB")
    ld = ImageDraw.Draw(limg, "RGBA")

    # Rãnh vỏ bóc sần trên nửa trên
    for ry in (36, 92, 148, 206):
        ld.line([(0, ry), (180, ry + 5), (360, ry - 4), (S, ry + 2)], fill=(48, 29, 15, 165), width=3)
    # Vết nứt hướng tâm trên mặt cắt đầu gỗ
    for a_deg in (25, 155, 260):
        ar = math.radians(a_deg)
        ld.line([(128, 384), (128 + int(math.cos(ar) * 86), 384 + int(math.sin(ar) * 86))], fill=(66, 42, 22, 185), width=2)

    log_rope_p = os.path.join(HERE, "tex_plank_log_rope.png")
    limg.save(log_rope_p)

    return plank_p, log_rope_p


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, img_path: str, roughness: float = 0.86, tint=(1.0, 1.0, 1.0, 1.0)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path)
    tx.image.pack()
    bsdf.inputs["Base Color"].default_value = tint
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def _clamp(val: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, val))


def add_plank(
    bm,
    uv_layer,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    yaw: float,
    band_idx: int,
    bevel: float = 0.014,
    mat_idx: int = 0,
) -> None:
    before_faces = set(bm.faces)
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    sx, sy, sz = size
    bmesh.ops.transform(bm, matrix=Matrix.Diagonal((sx, sy, sz, 1.0)), verts=vs)
    if bevel > 0.0:
        edges = list({e for v in vs for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")

    new_faces = [f for f in bm.faces if f not in before_faces]
    new_verts = list({v for f in new_faces for v in f.verts})
    bm.normal_update()

    # Hai dải ván trên tex_plank_wood.png
    if band_idx % 2 == 0:
        v_top_lo, v_top_hi = 0.64, 0.95
        v_side_lo, v_side_hi = 0.53, 0.63
    else:
        v_top_lo, v_top_hi = 0.14, 0.45
        v_side_lo, v_side_hi = 0.03, 0.13

    x_off = center[0]
    for f in new_faces:
        f.material_index = mat_idx
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            co = lp.vert.co
            # Căn u theo tọa độ x thực để đinh gỗ thẳng hàng trên 2 phao gỗ (±0.49m)
            u_x = _clamp((co.x + x_off) / 1.54 + 0.5, 0.02, 0.98)
            if az >= ax and az >= ay:
                v_y = _clamp(co.y / sy + 0.5, 0.0, 1.0)
                lp[uv_layer].uv = (u_x, v_top_lo + v_y * (v_top_hi - v_top_lo))
            elif ay >= ax:
                v_z = _clamp(co.z / sz + 0.5, 0.0, 1.0)
                lp[uv_layer].uv = (u_x, v_side_lo + v_z * (v_side_hi - v_side_lo))
            else:
                u_end = _clamp(0.05 + (co.y / sy + 0.5) * 0.12, 0.02, 0.22)
                v_z = _clamp(co.z / sz + 0.5, 0.0, 1.0)
                lp[uv_layer].uv = (u_end, v_side_lo + v_z * (v_top_hi - v_side_lo) * 0.7)

    xf = Matrix.Translation(center) @ Matrix.Rotation(yaw, 4, "Z")
    bmesh.ops.transform(bm, matrix=xf, verts=new_verts)


def add_log_y(
    bm,
    uv_layer,
    x_pos: float,
    y_min: float,
    y_max: float,
    radius: float = 0.11,
    center_z: float = 0.11,
    segs: int = 12,
    rings: int = 8,
    seed: int = 1,
    mat_idx: int = 1,
) -> None:
    """Khúc gỗ tròn dọc trục Y với vỏ bóc sần và mặt cắt đầu gỗ."""
    chamfer = 0.024
    ys = [y_min, y_min + chamfer]
    for i in range(1, rings - 1):
        t = i / (rings - 1)
        ys.append((y_min + chamfer) + t * ((y_max - chamfer) - (y_min + chamfer)))
    ys.extend([y_max - chamfer, y_max])

    ring_verts: list[list] = []
    for ri, yv in enumerate(ys):
        t_y = (yv - y_min) / max(1e-5, y_max - y_min)
        r_base = radius * 0.90 if ri in (0, len(ys) - 1) else radius
        cur_ring = []
        for si in range(segs):
            theta = (2.0 * math.pi * si) / segs
            # Sần vỏ bóc nhẹ ở giữa thân gỗ; giữ đáy (sin ~ -1) chạm phẳng z=0.0
            bottom_weight = max(0.0, -math.sin(theta)) ** 4
            if ri in (0, len(ys) - 1):
                dr = 0.0
            else:
                dr = (
                    0.0055 * math.sin(3.0 * theta + 5.2 * t_y + seed * 1.7)
                    + 0.0040 * math.cos(5.0 * theta - 3.8 * t_y + seed * 0.9)
                ) * (1.0 - bottom_weight)
            rr = r_base + dr
            vx = x_pos + rr * math.cos(theta)
            vz = max(0.0, center_z + rr * math.sin(theta))
            cur_ring.append(bm.verts.new((vx, yv, vz)))
        ring_verts.append(cur_ring)

    # Mặt bên vỏ gỗ
    for ri in range(len(ring_verts) - 1):
        u0 = 0.04 + 0.92 * ((ys[ri] - y_min) / (y_max - y_min))
        u1 = 0.04 + 0.92 * ((ys[ri + 1] - y_min) / (y_max - y_min))
        for si in range(segs):
            sn = (si + 1) % segs
            v00 = ring_verts[ri][si]
            v10 = ring_verts[ri][sn]
            v11 = ring_verts[ri + 1][sn]
            v01 = ring_verts[ri + 1][si]
            f = bm.faces.new((v00, v01, v11, v10))
            f.material_index = mat_idx
            f.smooth = False
            va = 0.54 + 0.42 * (si / segs)
            vb = 0.54 + 0.42 * ((si + 1) / segs)
            f.loops[0][uv_layer].uv = (u0, va)
            f.loops[1][uv_layer].uv = (u1, va)
            f.loops[2][uv_layer].uv = (u1, vb)
            f.loops[3][uv_layer].uv = (u0, vb)

    # Mặt cắt hai đầu gỗ (UV vào hình tròn vân gỗ tại (0.25, 0.25))
    for end_idx, rev in ((0, False), (-1, True)):
        verts_cap = list(ring_verts[end_idx])
        if rev:
            verts_cap.reverse()
        fc = bm.faces.new(verts_cap)
        fc.material_index = mat_idx
        fc.smooth = False
        for lp in fc.loops:
            dx = (lp.vert.co.x - x_pos) / radius
            dz = (lp.vert.co.z - center_z) / radius
            lp[uv_layer].uv = (0.25 + dx * 0.19, 0.25 + dz * 0.19)


def add_corner_post(
    bm,
    uv_layer,
    base: Vector,
    top: Vector,
    r_base: float = 0.052,
    r_top: float = 0.045,
    segs: int = 8,
    mat_idx: int = 1,
) -> None:
    """Cọc gỗ ngắn nhỏ ở góc mép bè với đầu cắt có vát mép."""
    axis = (top - base).normalized()
    ref = Vector((1.0, 0.0, 0.0)) if abs(axis.x) < 0.9 else Vector((0.0, 1.0, 0.0))
    u_ax = axis.cross(ref).normalized()
    v_ax = axis.cross(u_ax).normalized()

    chamfer_pt = top - axis * 0.012
    specs = [
        (base, r_base),
        (chamfer_pt, r_top),
        (top, r_top * 0.84),
    ]
    rings = []
    for c_pt, rr in specs:
        ring = []
        for si in range(segs):
            th = (2.0 * math.pi * si) / segs
            p = c_pt + rr * (math.cos(th) * u_ax + math.sin(th) * v_ax)
            ring.append(bm.verts.new(p))
        rings.append(ring)

    for ri in range(len(rings) - 1):
        u0 = 0.06 + 0.65 * (ri / (len(rings) - 1))
        u1 = 0.06 + 0.65 * ((ri + 1) / (len(rings) - 1))
        for si in range(segs):
            sn = (si + 1) % segs
            f = bm.faces.new((rings[ri][si], rings[ri][sn], rings[ri + 1][sn], rings[ri + 1][si]))
            f.material_index = mat_idx
            f.smooth = False
            va = 0.54 + 0.42 * (si / segs)
            vb = 0.54 + 0.42 * ((si + 1) / segs)
            f.loops[0][uv_layer].uv = (u0, va)
            f.loops[1][uv_layer].uv = (u0, vb)
            f.loops[2][uv_layer].uv = (u1, vb)
            f.loops[3][uv_layer].uv = (u1, va)

    # Nắp đáy và nắp đỉnh cọc (mặt cắt vân gỗ)
    f_bot = bm.faces.new(list(reversed(rings[0])))
    f_bot.material_index = mat_idx
    f_bot.smooth = False
    for lp in f_bot.loops:
        lp[uv_layer].uv = (0.25, 0.25)

    f_top = bm.faces.new(rings[-1])
    f_top.material_index = mat_idx
    f_top.smooth = False
    for lp in f_top.loops:
        d = lp.vert.co - top
        dx = d.dot(u_ax) / r_top
        dy = d.dot(v_ax) / r_top
        lp[uv_layer].uv = (0.25 + dx * 0.17, 0.25 + dy * 0.17)


def add_rope_tube(
    bm,
    uv_layer,
    pts: list[Vector],
    radius: float = 0.016,
    segs: int = 6,
    closed: bool = True,
    ref_axis: Vector | tuple[float, float, float] | None = None,
    u_span: float = 0.42,
    mat_idx: int = 1,
) -> None:
    """Ống dây thừng bện khép kín hoặc có nút bịt hai đầu, UV ánh xạ vào góc dây thừng gai."""
    ref = Vector(ref_axis) if ref_axis is not None else Vector((1.0, 0.0, 0.0))
    n = len(pts)
    rings = []
    for i in range(n):
        if closed:
            t = (pts[(i + 1) % n] - pts[(i - 1) % n]).normalized()
        else:
            p_prev = pts[max(0, i - 1)]
            p_next = pts[min(n - 1, i + 1)]
            t = (p_next - p_prev).normalized()

        n_vec = t.cross(ref)
        if n_vec.length < 1e-4:
            alt = Vector((0.0, 1.0, 0.0)) if abs(ref.y) < 0.9 else Vector((0.0, 0.0, 1.0))
            n_vec = t.cross(alt)
        n_vec.normalize()
        b_vec = t.cross(n_vec).normalized()

        ring = []
        for j in range(segs):
            ang = (2.0 * math.pi * j) / segs
            p = pts[i] + radius * (math.cos(ang) * n_vec + math.sin(ang) * b_vec)
            ring.append(bm.verts.new(p))
        rings.append(ring)

    seg_count = n if closed else n - 1
    for i in range(seg_count):
        ni = (i + 1) % n
        u0 = 0.53 + u_span * (i / max(1, seg_count))
        u1 = 0.53 + u_span * ((i + 1) / max(1, seg_count))
        for j in range(segs):
            nj = (j + 1) % segs
            f = bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
            f.material_index = mat_idx
            f.smooth = False
            v0 = 0.05 + 0.38 * (j / segs)
            v1 = 0.05 + 0.38 * ((j + 1) / segs)
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)

    if not closed:
        for cap_verts in (list(reversed(rings[0])), rings[-1]):
            fc = bm.faces.new(cap_verts)
            fc.material_index = mat_idx
            fc.smooth = False
            for lp in fc.loops:
                lp[uv_layer].uv = (0.74, 0.24)


def add_corner_lashing(bm, uv_layer, x_log: float, y_plank: float, y_end_dir: float, mat_idx: int = 1) -> None:
    """Quấn 2 vòng dây chéo buộc ván vào phao + 1 vòng đai quanh phao ngay sát mép ván."""
    # Hai vòng quấn chặt ván vào phao gỗ
    for dx_off, skew in ((-0.044, 0.018), (0.044, -0.018)):
        pts = [
            Vector((x_log + dx_off - skew, y_plank - 0.165, 0.328)),
            Vector((x_log + dx_off, y_plank, 0.332)),
            Vector((x_log + dx_off + skew, y_plank + 0.165, 0.328)),
            Vector((x_log + dx_off + skew, y_plank + 0.198, 0.305)),
            Vector((x_log + dx_off + skew * 0.5, y_plank + 0.198, 0.205)),
            Vector((x_log + dx_off, y_plank + 0.135, 0.105)),
            Vector((x_log + dx_off, y_plank, 0.022)),
            Vector((x_log + dx_off, y_plank - 0.135, 0.105)),
            Vector((x_log + dx_off - skew * 0.5, y_plank - 0.198, 0.205)),
            Vector((x_log + dx_off - skew, y_plank - 0.198, 0.305)),
        ]
        add_rope_tube(bm, uv_layer, pts, radius=0.016, segs=6, closed=True, ref_axis=Vector((1.0, 0.0, 0.0)), u_span=0.42, mat_idx=mat_idx)

    # Vòng dây đai ôm quanh thân phao gỗ ngay sát cạnh ngoài ván
    y_collar = y_plank + y_end_dir * 0.208
    collar_pts = []
    n_c = 10
    r_c = 0.114
    for i in range(n_c):
        th = (2.0 * math.pi * i) / n_c
        vx = x_log + r_c * math.cos(th)
        vz = max(0.020, 0.112 + r_c * math.sin(th))
        collar_pts.append(Vector((vx, y_collar, vz)))
    add_rope_tube(bm, uv_layer, collar_pts, radius=0.015, segs=6, closed=True, ref_axis=Vector((0.0, 1.0, 0.0)), u_span=0.38, mat_idx=mat_idx)


def build_model() -> None:
    if HAS_PIL:
        plank_p, log_rope_p = generate_textures()
    else:
        subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
        plank_p = os.path.join(HERE, "tex_plank_wood.png")
        log_rope_p = os.path.join(HERE, "tex_plank_log_rope.png")

    clear_scene()
    col = bpy.context.scene.collection

    mat_plank = make_mat("mat_plank_wood", plank_p, roughness=0.84, tint=(0.68, 0.49, 0.29, 1.0))
    mat_log_rope = make_mat("mat_plank_log_rope", log_rope_p, roughness=0.88, tint=(0.56, 0.40, 0.24, 1.0))

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    # 1. Hai khúc gỗ tròn làm phao đỡ chạy dọc Blender Y (z = 0.00 .. 0.22 m)
    add_log_y(bm, uv_layer, x_pos=-0.49, y_min=-1.20, y_max=1.20, radius=0.11, center_z=0.11, segs=12, rings=8, seed=11, mat_idx=1)
    add_log_y(bm, uv_layer, x_pos=+0.49, y_min=-1.17, y_max=1.18, radius=0.11, center_z=0.11, segs=12, rings=8, seed=23, mat_idx=1)

    # 2. Năm tấm ván gỗ bản rộng ghép ngang bên trên (z = 0.20 .. 0.32 m, mặt trên phẳng đều tại 0.32 m)
    plank_specs = [
        # (y_center, x_offset, len_x, width_y, yaw)
        (-0.88, +0.012, 1.46, 0.38, +0.010),
        (-0.44, -0.010, 1.50, 0.38, -0.011),
        ( 0.00, +0.010, 1.48, 0.38, +0.008),
        (+0.44, -0.006, 1.51, 0.38, -0.009),
        (+0.88, +0.006, 1.47, 0.38, +0.011),
    ]
    for i, (py, px, plen, pwid, yaw) in enumerate(plank_specs):
        add_plank(
            bm,
            uv_layer,
            center=(px, py, 0.26),
            size=(plen, pwid, 0.12),
            yaw=yaw,
            band_idx=i,
            bevel=0.014,
            mat_idx=0,
        )

    # 3. Bốn góc quấn vòng dây thừng bện chặt giữ ván vào phao gỗ
    for x_log in (-0.49, +0.49):
        for y_plank, y_dir in ((-0.88, -1.0), (+0.88, +1.0)):
            add_corner_lashing(bm, uv_layer, x_log, y_plank, y_dir, mat_idx=1)

    # 4. Một cọc gỗ ngắn nhỏ với mẩu dây thừng quấn ở góc mép bè (cao thêm ~0.12 m, tổng ~0.44 m)
    post_base = Vector((0.60, 0.98, 0.205))
    post_top = Vector((0.62, 1.00, 0.44))
    add_corner_post(bm, uv_layer, post_base, post_top, r_base=0.048, r_top=0.041, segs=8, mat_idx=1)

    # Mẩu dây thừng quấn xoắn quanh cọc góc + đầu dây rủ gọn trên mép ván
    post_dir = (post_top - post_base).normalized()
    helix_pts = []
    n_h = 18
    turns = 2.35
    for i in range(n_h):
        t = i / (n_h - 1)
        ang = t * turns * 2.0 * math.pi + 0.4
        z_cur = 0.336 + t * 0.062
        frac = (z_cur - post_base.z) / (post_top.z - post_base.z)
        c_xy = post_base.lerp(post_top, frac)
        r_ring = 0.048 - frac * 0.007 + 0.006
        helix_pts.append(Vector((c_xy.x + r_ring * math.cos(ang), c_xy.y + r_ring * math.sin(ang), z_cur)))
    # Đuôi dây ngắn rủ nhẹ xuống mép ngoài phía trước của tấm ván
    helix_pts.append(Vector((0.662, 1.025, 0.355)))
    helix_pts.append(Vector((0.692, 1.010, 0.328)))
    add_rope_tube(bm, uv_layer, helix_pts, radius=0.013, segs=6, closed=False, ref_axis=post_dir, u_span=0.40, mat_idx=1)

    # Đảm bảo đáy chạm z = 0.0 và hướng pháp tuyến chuẩn
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    min_z = min(v.co.z for v in bm.verts)
    if abs(min_z) > 1e-6:
        bmesh.ops.translate(bm, verts=bm.verts, vec=(0.0, 0.0, -min_z))

    for f in bm.faces:
        f.smooth = False

    mesh = bpy.data.meshes.new("OasisFloatingPlank_mesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_plank)
    mesh.materials.append(mat_log_rope)

    obj = bpy.data.objects.new("OasisFloatingPlank", mesh)
    col.objects.link(obj)

    blend_path = os.path.join(HERE, "oasis_floating_plank.blend")
    glb_path = os.path.join(HERE, "oasis_floating_plank.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print("DONE oasis_floating_plank ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
