"""
Tạo asset 3D: Oasis Reed Clump (Khóm lau sậy & bông cỏ lau ven hồ ốc đảo)
Thư mục nguồn: assets/models/desert/oasis_reed_clump/
Đầu ra: tex_reed_blade.png, tex_cattail_head.png, oasis_reed_clump.blend, oasis_reed_clump.glb
Quy cách:
  - Kích thước mục tiêu: X ~ 1.55m, Blender Y (Godot Z) ~ 1.45m, Blender Z (Godot Y) ~ 1.85m
  - min_z = 0.0, mặt trước hướng +Y trong Blender (-Z trong Godot)
  - 3 cụm gốc bùn/cỏ thấp (z = 0.0..0.18m), 16 thân sậy thon cong, 6 bông cỏ lau + mũi nhọn, 20 phiến lá 3D cong rủ.
"""
import math
import os
import subprocess
import sys
import numpy as np

try:
    import bpy
    import bmesh
    from mathutils import Vector
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    from PIL import Image, ImageDraw, ImageFilter
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def _noise(h, w, scale, seed):
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8), "L").resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def _smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / np.maximum(1e-6, edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def generate_textures():
    S = 512

    # --- 1. tex_reed_blade.png: xanh lục ốc đảo tươi chuyển vàng cát ấm ở gốc + sọc gân lá dọc ---
    # Row 0 là cạnh trên (UV v = 1.0 = ngọn lá), row S-1 là cạnh dưới (UV v = 0.0 = gốc lá/bùn).
    v = 1.0 - np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]
    u = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]

    # Nhiễu kéo dọc theo thân/lá để tạo thớ gân tự nhiên
    n_streak = _noise(S, S, 16, 2021)
    n_fine = _noise(S // 4, S, 6, 2022)
    n_fine = np.asarray(
        Image.fromarray((n_fine * 255).astype(np.uint8), "L").resize((S, S), Image.Resampling.BILINEAR),
        dtype=np.float32,
    ) / 255.0

    # Bảng màu theo v (shape (S, 1, 3)): bùn cát sát gốc (0.00..0.06) -> vàng cát ấm (0.08..0.22) -> xanh ốc đảo tươi (0.28..0.85) -> ngọn sáng ấm
    vv = v[..., None]
    c_mud = np.array([[[0.42, 0.33, 0.19]]], dtype=np.float32)
    c_sand = np.array([[[0.78, 0.67, 0.33]]], dtype=np.float32)
    c_olive = np.array([[[0.46, 0.65, 0.24]]], dtype=np.float32)
    c_green = np.array([[[0.19, 0.56, 0.20]]], dtype=np.float32)
    c_tip = np.array([[[0.31, 0.67, 0.23]]], dtype=np.float32)

    w_sand = _smoothstep(0.00, 0.08, vv)
    w_olive = _smoothstep(0.10, 0.24, vv)
    w_green = _smoothstep(0.22, 0.42, vv)
    w_tip = _smoothstep(0.75, 0.98, vv)

    base = c_mud * (1.0 - w_sand) + c_sand * w_sand
    base = base * (1.0 - w_olive) + c_olive * w_olive
    base = base * (1.0 - w_green) + c_green * w_green
    base = base * (1.0 - w_tip) + c_tip * w_tip

    # Sọc gân lá dọc theo trục u + gân chính nổi sáng ở giữa (u = 0.5), tắt dần ở vùng bùn gốc (v < 0.08)
    vein_fade = _smoothstep(0.06, 0.14, v)
    veins = (np.sin(u * 2.0 * math.pi * 16.0) * 0.5 + np.sin(u * 2.0 * math.pi * 6.0) * 0.5) * vein_fade
    midrib = np.exp(-((u - 0.5) / 0.055) ** 2) * vein_fade
    edge_shade = _smoothstep(0.0, 0.10, u) * _smoothstep(1.0, 0.90, u)

    arr_b = np.zeros((S, S, 3), dtype=np.float32)
    arr_b[..., 0] = base[..., 0] + midrib * 0.12 + veins * 0.022 + (n_fine - 0.5) * 0.05 + (n_streak - 0.5) * 0.04
    arr_b[..., 1] = base[..., 1] + midrib * 0.14 + veins * 0.040 + (n_fine - 0.5) * 0.07 + (n_streak - 0.5) * 0.05
    arr_b[..., 2] = base[..., 2] + midrib * 0.04 + veins * 0.014 + (n_fine - 0.5) * 0.035
    arr_b *= (0.84 + 0.16 * edge_shade[..., None])
    arr_b = np.clip(arr_b, 0.0, 1.0)

    img_blade = Image.fromarray((arr_b * 255).astype(np.uint8), "RGB")
    vein_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw_b = ImageDraw.Draw(vein_layer, "RGBA")
    # Vẽ các đường gân dọc stylized chỉ từ ngọn xuống vùng cổ rễ (không lem vào vùng bùn v < 0.08)
    y_bot = int(S * 0.89)
    for frac in np.linspace(0.10, 0.90, 11):
        px = int(frac * (S - 1))
        is_mid = abs(frac - 0.5) < 0.03
        col_line = (176, 218, 102, 135) if is_mid else (38, 100, 40, 85)
        draw_b.line([(px, 0), (px, y_bot)], fill=col_line, width=4 if is_mid else 2)
    img_blade = Image.alpha_composite(img_blade.convert("RGBA"), vein_layer).convert("RGB")
    blade_path = os.path.join(OUT_DIR, "tex_reed_blade.png")
    img_blade.filter(ImageFilter.SMOOTH).save(blade_path)

    # --- 2. tex_cattail_head.png: nâu nhung ấm + hạt bông cỏ lau ở viền ---
    n_velvet = _noise(S, S, 10, 3031)
    n_grain = _noise(S, S // 2, 4, 3032)
    n_grain = np.asarray(
        Image.fromarray((n_grain * 255).astype(np.uint8), "L").resize((S, S), Image.Resampling.BILINEAR),
        dtype=np.float32,
    ) / 255.0

    # Vùng bông cỏ lau trắng kem ở viền trên & viền dưới (tạo rìa bông gợn sóng tự nhiên)
    wave_bot = 0.09 + 0.045 * np.sin(u * 2.0 * math.pi * 5.0 + 0.4) + (n_velvet - 0.5) * 0.06
    wave_top = 0.91 - 0.045 * np.sin(u * 2.0 * math.pi * 4.0 + 1.2) + (n_velvet - 0.5) * 0.06
    fluff_mask = np.clip(
        (1.0 - _smoothstep(wave_bot - 0.03, wave_bot + 0.035, v))
        + _smoothstep(wave_top - 0.035, wave_top + 0.03, v),
        0.0,
        1.0,
    )

    c_brown_dark = np.array([0.33, 0.17, 0.09], dtype=np.float32)
    c_brown_warm = np.array([0.50, 0.28, 0.14], dtype=np.float32)
    c_fluff = np.array([0.92, 0.87, 0.74], dtype=np.float32)

    # Độ đậm nhạt nhung ấm + sọc mịn ngang của bông cỏ lau
    band = 0.5 + 0.5 * np.sin(v * 2.0 * math.pi * 22.0)
    velvet = c_brown_dark * (1.0 - n_velvet[..., None]) + c_brown_warm * n_velvet[..., None]
    velvet += (n_grain[..., None] - 0.5) * 0.09 + (band[..., None] - 0.5) * 0.035
    velvet = np.clip(velvet, 0.0, 1.0)

    arr_c = velvet * (1.0 - fluff_mask[..., None]) + c_fluff * fluff_mask[..., None]
    arr_c = np.clip(arr_c, 0.0, 1.0)

    img_cat = Image.fromarray((arr_c * 255).astype(np.uint8), "RGB")
    fluff_layer = Image.new("RGBA", (S, S), (240, 230, 202, 0))
    draw_c = ImageDraw.Draw(fluff_layer, "RGBA")
    rng = np.random.default_rng(3033)
    # Hạt bông cỏ lau mềm mại tập trung ở hai viền trên/dưới bông lau
    for _ in range(150):
        px = int(rng.integers(6, S - 6))
        is_top = rng.random() < 0.5
        if rng.random() < 0.90:
            py = int(rng.integers(10, 78)) if is_top else int(rng.integers(S - 78, S - 10))
        else:
            py = int(rng.integers(78, 120)) if is_top else int(rng.integers(S - 120, S - 78))
        rad = int(rng.integers(3, 7))
        alpha = int(rng.integers(110, 210))
        draw_c.ellipse([px - rad, py - rad, px + rad, py + rad], fill=(240, 230, 202, alpha))

    fluff_layer = fluff_layer.filter(ImageFilter.GaussianBlur(radius=1.2))
    img_cat = Image.alpha_composite(img_cat.convert("RGBA"), fluff_layer).convert("RGB")
    cattail_path = os.path.join(OUT_DIR, "tex_cattail_head.png")
    img_cat.save(cattail_path)
    return blade_path, cattail_path


def make_mat(name, img_path, roughness=0.72, tint=(1, 1, 1, 1)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path, check_existing=True)
    if tx.image.packed_file is None:
        tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = roughness
    mat.roughness = roughness
    mat.diffuse_color = tint
    nt.nodes.active = tx
    return mat


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return os.path.join(OUT_DIR, "tex_reed_blade.png"), os.path.join(OUT_DIR, "tex_cattail_head.png")


def _bezier(p0, p1, p2, p3, t):
    u = 1.0 - t
    return (u ** 3) * p0 + 3.0 * (u ** 2) * t * p1 + 3.0 * u * (t ** 2) * p2 + (t ** 3) * p3


def _bezier_tan(p0, p1, p2, p3, t):
    u = 1.0 - t
    return 3.0 * (u ** 2) * (p1 - p0) + 6.0 * u * t * (p2 - p1) + 3.0 * (t ** 2) * (p3 - p2)


def _add_tube_along(bm, uv_layer, pts, radii, segs, mat_idx, u_range=(0.12, 0.88), v_range=(0.04, 0.96), cap_tip=True):
    """Tạo khối trụ faceted khép kín dọc theo danh sách điểm 3D (parallel transport không xoắn)."""
    n_pts = len(pts)
    t_prev = (pts[1] - pts[0]).normalized()
    ref = Vector((1.0, 0.0, 0.0)) if abs(t_prev.x) < 0.82 else Vector((0.0, 1.0, 0.0))
    n_vec = (ref - t_prev * ref.dot(t_prev)).normalized()
    b_vec = t_prev.cross(n_vec).normalized()

    rings = []
    for i in range(n_pts):
        if i == 0:
            t_cur = t_prev
        elif i == n_pts - 1:
            t_cur = (pts[i] - pts[i - 1]).normalized()
        else:
            t_cur = (pts[i + 1] - pts[i - 1]).normalized()
        q = t_prev.rotation_difference(t_cur)
        n_vec = (q @ n_vec).normalized()
        b_vec = t_cur.cross(n_vec).normalized()
        t_prev = t_cur

        r = radii[i]
        ring = []
        for k in range(segs):
            ang = (2.0 * math.pi * k) / segs
            offset = (n_vec * math.cos(ang) + b_vec * math.sin(ang)) * r
            ring.append(bm.verts.new(pts[i] + offset))
        rings.append(ring)

    new_faces = []
    u0, u1 = u_range
    v0, v1 = v_range
    for i in range(n_pts - 1):
        vi0 = v0 + (v1 - v0) * (float(i) / (n_pts - 1))
        vi1 = v0 + (v1 - v0) * (float(i + 1) / (n_pts - 1))
        for k in range(segs):
            kn = (k + 1) % segs
            uk0 = u0 + (u1 - u0) * (0.5 + 0.5 * math.cos(2.0 * math.pi * k / segs))
            uk1 = u0 + (u1 - u0) * (0.5 + 0.5 * math.cos(2.0 * math.pi * kn / segs))
            f = bm.faces.new((rings[i][k], rings[i][kn], rings[i + 1][kn], rings[i + 1][k]))
            f.material_index = mat_idx
            uvs = [(uk0, vi0), (uk1, vi0), (uk1, vi1), (uk0, vi1)]
            for lp, uv in zip(f.loops, uvs):
                lp[uv_layer].uv = uv
            new_faces.append(f)

    # Bịt đáy
    f_bot = bm.faces.new(list(reversed(rings[0])))
    f_bot.material_index = mat_idx
    for lp in f_bot.loops:
        lp[uv_layer].uv = (0.5, v0)
    new_faces.append(f_bot)

    # Bịt đỉnh
    if cap_tip:
        f_top = bm.faces.new(rings[-1])
        f_top.material_index = mat_idx
        for lp in f_top.loops:
            lp[uv_layer].uv = (0.5, v1)
        new_faces.append(f_top)

    bmesh.ops.recalc_face_normals(bm, faces=new_faces)


def _add_mound(bm, uv_layer, cx, cy, rx, ry, height, seed, mat_idx):
    """Tạo 1 cụm gốc bùn hữu cơ low-poly có đáy phẳng tuyệt đối tại z = 0.0."""
    rng = np.random.default_rng(seed)
    segs = 9
    bot_c = bm.verts.new((cx, cy, 0.0))
    top_c = bm.verts.new((cx, cy, height))
    ring_b, ring_m, ring_t = [], [], []
    for k in range(segs):
        ang = (2.0 * math.pi * k) / segs
        jit = 0.84 + 0.30 * float(rng.random())
        dx = math.cos(ang) * rx * jit
        dy = math.sin(ang) * ry * jit
        ring_b.append(bm.verts.new((cx + dx, cy + dy, 0.0)))
        ring_m.append(bm.verts.new((cx + dx * 0.86, cy + dy * 0.86, height * (0.48 + 0.14 * float(rng.random())))))
        ring_t.append(bm.verts.new((cx + dx * 0.45, cy + dy * 0.45, height * (0.86 + 0.14 * float(rng.random())))))

    new_faces = []
    for k in range(segs):
        kn = (k + 1) % segs
        f0 = bm.faces.new((bot_c, ring_b[kn], ring_b[k]))
        f1 = bm.faces.new((ring_b[k], ring_b[kn], ring_m[kn], ring_m[k]))
        f2 = bm.faces.new((ring_m[k], ring_m[kn], ring_t[kn], ring_t[k]))
        f3 = bm.faces.new((top_c, ring_t[k], ring_t[kn]))
        for f, v_lo, v_hi in ((f0, 0.005, 0.015), (f1, 0.01, 0.035), (f2, 0.03, 0.05), (f3, 0.045, 0.055)):
            f.material_index = mat_idx
            for lp in f.loops:
                u_val = 0.2 + 0.6 * ((lp.vert.co.x - cx) / max(0.1, rx) * 0.5 + 0.5)
                v_val = v_lo if lp.vert.co.z < height * 0.45 else v_hi
                lp[uv_layer].uv = (max(0.05, min(0.95, u_val)), v_val)
            new_faces.append(f)
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)


def _add_grass_tuft(bm, uv_layer, cx, cy, az, height, width, tilt_rad, mat_idx):
    """Lá cỏ thấp quanh cụm bùn gốc (bắt đầu từ z = 0.0, cao <= 0.18m)."""
    dir_xy = Vector((math.cos(az), math.sin(az), 0.0))
    side_xy = Vector((-math.sin(az), math.cos(az), 0.0))
    p0 = Vector((cx, cy, 0.0))
    p1 = p0 + dir_xy * (math.sin(tilt_rad) * height * 0.52) + Vector((0.0, 0.0, math.cos(tilt_rad) * height * 0.56))
    p2 = p0 + dir_xy * (math.sin(tilt_rad) * height * 1.15) + Vector((0.0, 0.0, math.cos(tilt_rad) * height))

    th0, th1 = 0.006, 0.004
    r0 = [
        bm.verts.new(p0 - side_xy * width * 0.5),
        bm.verts.new(p0 + Vector((0, 0, th0))),
        bm.verts.new(p0 + side_xy * width * 0.5),
        bm.verts.new(p0 + dir_xy * 0.005),
    ]
    # Đảm bảo đáy cỏ thấp không xuống dưới 0.0
    for v in r0:
        v.co.z = max(0.0, v.co.z)

    r1 = [
        bm.verts.new(p1 - side_xy * width * 0.34),
        bm.verts.new(p1 + Vector((-dir_xy.x * th1, -dir_xy.y * th1, th1))),
        bm.verts.new(p1 + side_xy * width * 0.34),
        bm.verts.new(p1 + Vector((dir_xy.x * th1, dir_xy.y * th1, -th1 * 0.5))),
    ]
    for v in r1:
        v.co.z = max(0.01, v.co.z)
    tip = bm.verts.new(p2)

    new_faces = []
    u_cols = [0.10, 0.50, 0.90, 0.50]
    for k in range(4):
        kn = (k + 1) % 4
        fq = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
        fq.material_index = mat_idx
        for lp, uv in zip(fq.loops, [(u_cols[k], 0.06), (u_cols[kn], 0.06), (u_cols[kn], 0.24), (u_cols[k], 0.24)]):
            lp[uv_layer].uv = uv
        new_faces.append(fq)

        ft = bm.faces.new((r1[k], r1[kn], tip))
        ft.material_index = mat_idx
        for lp, uv in zip(ft.loops, [(u_cols[k], 0.24), (u_cols[kn], 0.24), (0.50, 0.42)]):
            lp[uv_layer].uv = uv
        new_faces.append(ft)

    fb = bm.faces.new((r0[3], r0[2], r0[1], r0[0]))
    fb.material_index = mat_idx
    for lp in fb.loops:
        lp[uv_layer].uv = (0.50, 0.05)
    new_faces.append(fb)
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)


def _add_leaf_blade(bm, uv_layer, origin, az, reach, arch_h, drop_z, max_w, sway, roll_rad, v_start, mat_idx):
    """Tạo 1 phiến lá sậy 3D tiết diện thoi 4 cạnh cong rủ (không bị tàng hình ở mọi góc)."""
    dir_xy = Vector((math.cos(az), math.sin(az), 0.0))
    side_xy = Vector((-math.sin(az), math.cos(az), 0.0))

    p0 = Vector(origin)
    p1 = p0 + dir_xy * (reach * 0.24) + Vector((0.0, 0.0, arch_h * 1.15))
    p2 = p0 + dir_xy * (reach * 0.78) + side_xy * (sway * 0.55) + Vector((0.0, 0.0, arch_h * 0.96))
    tip_z = max(0.10, p0.z + arch_h - drop_z)
    p3 = Vector((p0.x + dir_xy.x * reach + side_xy.x * sway, p0.y + dir_xy.y * reach + side_xy.y * sway, tip_z))

    n_segs = 6
    rings = []
    s_vals = []
    for i in range(n_segs):
        s = float(i) / n_segs
        s_vals.append(s)
        pos = _bezier(p0, p1, p2, p3, s)
        pos.z = max(0.05, pos.z)
        tan = _bezier_tan(p0, p1, p2, p3, s).normalized()
        w_vec = Vector((0.0, 0.0, 1.0)).cross(tan)
        if w_vec.length < 1e-4:
            w_vec = side_xy.copy()
        w_vec.normalize()
        u_vec = tan.cross(w_vec).normalized()
        if abs(roll_rad) > 1e-4:
            cr, sr = math.cos(roll_rad), math.sin(roll_rad)
            w_vec, u_vec = (w_vec * cr + u_vec * sr).normalized(), (u_vec * cr - w_vec * sr).normalized()

        half_w = max_w * 0.5 * math.sin(math.pi * (0.14 + 0.84 * s))
        th = 0.0065 * (1.0 - 0.65 * s)
        ring = [
            bm.verts.new(pos - w_vec * half_w + u_vec * (0.28 * th)),  # left
            bm.verts.new(pos + u_vec * (0.50 * th)),                    # top midrib
            bm.verts.new(pos + w_vec * half_w + u_vec * (0.28 * th)),  # right
            bm.verts.new(pos - u_vec * (0.85 * th)),                    # bottom keel
        ]
        rings.append(ring)

    p_tip = _bezier(p0, p1, p2, p3, 1.0)
    p_tip.z = max(0.08, p_tip.z)
    v_tip = bm.verts.new(p_tip)

    new_faces = []
    u_cols = [0.06, 0.50, 0.94, 0.50]
    v_end = 0.97
    for i in range(n_segs - 1):
        vi0 = v_start + (v_end - v_start) * s_vals[i]
        vi1 = v_start + (v_end - v_start) * s_vals[i + 1]
        for k in range(4):
            kn = (k + 1) % 4
            f = bm.faces.new((rings[i][k], rings[i][kn], rings[i + 1][kn], rings[i + 1][k]))
            f.material_index = mat_idx
            for lp, uv in zip(f.loops, [(u_cols[k], vi0), (u_cols[kn], vi0), (u_cols[kn], vi1), (u_cols[k], vi1)]):
                lp[uv_layer].uv = uv
            new_faces.append(f)

    # Ngọn lá thuôn nhọn
    vi_last = v_start + (v_end - v_start) * s_vals[-1]
    for k in range(4):
        kn = (k + 1) % 4
        ft = bm.faces.new((rings[-1][k], rings[-1][kn], v_tip))
        ft.material_index = mat_idx
        for lp, uv in zip(ft.loops, [(u_cols[k], vi_last), (u_cols[kn], vi_last), (0.50, v_end)]):
            lp[uv_layer].uv = uv
        new_faces.append(ft)

    fb = bm.faces.new((rings[0][3], rings[0][2], rings[0][1], rings[0][0]))
    fb.material_index = mat_idx
    for lp in fb.loops:
        lp[uv_layer].uv = (0.50, v_start)
    new_faces.append(fb)
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)


def _add_cattail_head(bm_cat, uv_cat, bm_stem, uv_stem, base_pt, axis_dir, head_len, head_rad, spike_len, mat_cat_idx, mat_spike_idx):
    """Tạo 1 bông cỏ lau hình trụ thuôn nâu nhung (~0.28m, r~0.045m) + mũi bông nhọn trên đỉnh."""
    d = axis_dir.normalized()
    # Bông cỏ lau: 6 lát cắt thuôn hai đầu
    profile = [
        (0.00, 0.28),
        (0.10, 0.88),
        (0.32, 1.00),
        (0.68, 0.98),
        (0.89, 0.84),
        (1.00, 0.24),
    ]
    pts = [base_pt + d * (head_len * t) for t, _ in profile]
    radii = [head_rad * rf for _, rf in profile]
    _add_tube_along(bm_cat, uv_cat, pts, radii, segs=8, mat_idx=mat_cat_idx, u_range=(0.06, 0.94), v_range=(0.03, 0.97))

    # Mũi bông nhọn trên đỉnh bông cỏ lau
    s_base = base_pt + d * (head_len * 0.96)
    s_pts = [s_base, s_base + d * (spike_len * 0.48), s_base + d * spike_len]
    s_radii = [head_rad * 0.22, head_rad * 0.13, 0.002]
    _add_tube_along(bm_stem, uv_stem, s_pts, s_radii, segs=4, mat_idx=mat_spike_idx, u_range=(0.30, 0.70), v_range=(0.08, 0.20))


def build():
    blade_p, cattail_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_mud = make_mat("mat_mud_base", blade_p, roughness=0.92, tint=(0.44, 0.35, 0.21, 1.0))
    mat_blade = make_mat("mat_reed_blade", blade_p, roughness=0.68, tint=(0.24, 0.62, 0.24, 1.0))
    mat_cattail = make_mat("mat_cattail_head", cattail_p, roughness=0.88, tint=(0.44, 0.24, 0.13, 1.0))

    # 1. 3 cụm gốc bùn/cỏ thấp ở chân (z = 0.0..0.18m)
    clusters = [
        (-0.08, -0.14, 0.30, 0.27, 0.15, 401),  # Cụm chính trung tâm-sau
        (0.24, 0.14, 0.25, 0.23, 0.13, 402),    # Cụm trước-phải
        (-0.26, 0.16, 0.23, 0.22, 0.12, 403),   # Cụm trước-trái
    ]
    bm_base = bmesh.new()
    uv_base = bm_base.loops.layers.uv.verify()
    for cx, cy, rx, ry, h, seed in clusters:
        _add_mound(bm_base, uv_base, cx, cy, rx, ry, h, seed, mat_idx=0)
        # Vòng cỏ thấp quanh mỗi cụm bùn (cao 0.13..0.18m, bám đất từ z=0.0)
        n_tufts = 6
        for j in range(n_tufts):
            az = (2.0 * math.pi * j) / n_tufts + (seed % 7) * 0.25
            tx = cx + math.cos(az) * (rx * 0.72)
            ty = cy + math.sin(az) * (ry * 0.72)
            th = 0.135 + 0.045 * (((j * 3 + seed) % 3) * 0.5)
            _add_grass_tuft(bm_base, uv_base, tx, ty, az, th, 0.062, tilt_rad=0.48 + 0.10 * (j % 2), mat_idx=1)

    for f in bm_base.faces:
        f.smooth = False
    m_base = bpy.data.meshes.new("BaseClumps_mesh")
    bm_base.normal_update()
    bm_base.to_mesh(m_base)
    bm_base.free()
    m_base.materials.append(mat_mud)
    m_base.materials.append(mat_blade)
    col.objects.link(bpy.data.objects.new("BaseClumps", m_base))

    # 2. 16 thân sậy thon vươn cao uốn cong + 6 bông cỏ lau + 20 phiến lá dài cong rủ
    # Định dạng stem: (cluster_idx, dx, dy, az_deg, lean, top_z, r_base, has_cattail, head_len, head_rad, spike_len)
    stems_spec = [
        # 6 thân chính mang bông cỏ lau (x, y, z xen kẽ rõ ở cả front & side)
        (0, -0.02,  0.02, 242, 0.12, 1.51, 0.025, True, 0.28, 0.046, 0.115),  # Đỉnh cao nhất ~ 1.85m
        (1,  0.02, -0.04,  18, 0.23, 1.35, 0.023, True, 0.28, 0.045, 0.110),
        (2, -0.02,  0.02, 152, 0.22, 1.24, 0.022, True, 0.27, 0.044, 0.105),
        (0,  0.11, -0.06, 318, 0.23, 1.28, 0.022, True, 0.28, 0.045, 0.105),
        (0, -0.12, -0.04, 210, 0.15, 1.10, 0.021, True, 0.27, 0.043, 0.100),
        (1, -0.14,  0.08,  98, 0.22, 1.04, 0.020, True, 0.26, 0.043, 0.095),
        # 10 thân sậy phụ không bông (tán xen kẽ, ngọn nhọn)
        (0,  0.04,  0.05,  45, 0.28, 1.44, 0.019, False, 0, 0, 0),
        (0, -0.06, -0.08, 265, 0.30, 1.32, 0.018, False, 0, 0, 0),
        (0,  0.12, -0.08, 340, 0.34, 1.16, 0.017, False, 0, 0, 0),
        (0, -0.12,  0.04, 175, 0.32, 1.22, 0.017, False, 0, 0, 0),
        (1,  0.06,  0.02, 355, 0.26, 1.18, 0.018, False, 0, 0, 0),
        (1,  0.02, -0.08, 290, 0.24, 0.96, 0.016, False, 0, 0, 0),
        (1, -0.04,  0.08, 105, 0.22, 1.06, 0.016, False, 0, 0, 0),
        (2, -0.04,  0.04, 130, 0.26, 1.08, 0.017, False, 0, 0, 0),
        (2,  0.04,  0.06,  92, 0.24, 0.92, 0.015, False, 0, 0, 0),
        (2, -0.08, -0.04, 200, 0.28, 0.86, 0.015, False, 0, 0, 0),
    ]

    bm_foliage = bmesh.new()
    uv_fol = bm_foliage.loops.layers.uv.verify()
    bm_cat = bmesh.new()
    uv_cat = bm_cat.loops.layers.uv.verify()

    for idx, (c_idx, dx, dy, az_deg, lean, top_z, r_base, has_cat, h_len, h_rad, sp_len) in enumerate(stems_spec):
        cx, cy = clusters[c_idx][0], clusters[c_idx][1]
        az = math.radians(az_deg)
        dir_xy = Vector((math.cos(az), math.sin(az), 0.0))
        p_start = Vector((cx + dx, cy + dy, 0.02))
        p_end = Vector((p_start.x + dir_xy.x * lean, p_start.y + dir_xy.y * lean, top_z))
        # Đường cong uốn tự nhiên (thẳng ở gốc, cong nhẹ về phía ngọn)
        c1 = p_start + Vector((0.0, 0.0, top_z * 0.42)) + dir_xy * (lean * 0.14)
        c2 = p_start + Vector((0.0, 0.0, top_z * 0.78)) + dir_xy * (lean * 0.56)

        n_rings = 7
        pts = [_bezier(p_start, c1, c2, p_end, float(i) / (n_rings - 1)) for i in range(n_rings)]
        r_tip = r_base * 0.46 if has_cat else 0.004
        radii = [r_base + (r_tip - r_base) * (float(i) / (n_rings - 1)) ** 0.85 for i in range(n_rings)]
        _add_tube_along(bm_foliage, uv_fol, pts, radii, segs=5, mat_idx=0, u_range=(0.18, 0.82), v_range=(0.03, 0.88))

        if has_cat:
            tan_top = (pts[-1] - pts[-2]).normalized()
            head_base = pts[-1] - tan_top * 0.04
            _add_cattail_head(
                bm_cat, uv_cat, bm_foliage, uv_fol,
                head_base, tan_top, h_len, h_rad, sp_len,
                mat_cat_idx=0, mat_spike_idx=0,
            )

    # 20 phiến lá sậy dài cong rủ nhiều tầng (Tầng thấp 8, Tầng giữa 7, Tầng trên 5)
    # (origin_xyz, az_deg, reach, arch_h, drop_z, max_w, sway, roll_deg, v_start)
    blades_spec = [
        # Tầng 1: 8 lá thấp tỏa rộng định hình tán X ~ 1.55m, Y ~ 1.45m (gốc z = 0.04..0.11m)
        (( 0.24,  0.14, 0.06),  10, 0.548, 0.46, 0.34, 0.046,  0.04,  10, 0.04),  # Vươn +X ~ +0.775
        ((-0.26,  0.16, 0.06), 172, 0.528, 0.44, 0.32, 0.046, -0.04, -10, 0.04),  # Vươn -X ~ -0.775
        (( 0.16,  0.18, 0.07),  86, 0.545, 0.45, 0.33, 0.045,  0.05,  12, 0.04),  # Vươn +Y ~ +0.725
        ((-0.06, -0.18, 0.07), 274, 0.545, 0.48, 0.35, 0.046, -0.04, -12, 0.04),  # Vươn -Y ~ -0.725
        (( 0.20,  0.10, 0.08),  48, 0.48,  0.52, 0.34, 0.044,  0.03,   8, 0.05),
        ((-0.22,  0.14, 0.08), 132, 0.48,  0.50, 0.32, 0.044, -0.05,  -8, 0.05),
        (( 0.02, -0.14, 0.08), 322, 0.50,  0.54, 0.36, 0.045,  0.04,   9, 0.05),
        ((-0.14, -0.14, 0.08), 220, 0.50,  0.52, 0.34, 0.044, -0.03,  -9, 0.05),
        # Tầng 2: 7 lá giữa vươn cong duyên dáng (gốc z = 0.16..0.34m)
        ((-0.04, -0.10, 0.20),  72, 0.44,  0.66, 0.38, 0.042, -0.05,  14, 0.14),
        (( 0.22,  0.12, 0.22), 342, 0.42,  0.62, 0.36, 0.040,  0.04, -12, 0.15),
        ((-0.24,  0.16, 0.20), 108, 0.42,  0.64, 0.36, 0.040,  0.05,  15, 0.14),
        ((-0.10, -0.16, 0.26), 192, 0.45,  0.68, 0.38, 0.042, -0.04, -14, 0.16),
        (( 0.04, -0.14, 0.28),  28, 0.43,  0.70, 0.39, 0.041,  0.05,  10, 0.16),
        (( 0.18,  0.18, 0.24), 140, 0.38,  0.60, 0.34, 0.038, -0.03, -10, 0.15),
        ((-0.18, -0.08, 0.32), 296, 0.40,  0.66, 0.35, 0.040,  0.04,  12, 0.18),
        # Tầng 3: 5 lá cao ôm thân (gốc z = 0.42..0.64m)
        ((-0.08, -0.15, 0.48), 248, 0.32,  0.72, 0.26, 0.036,  0.03,  10, 0.22),
        (( 0.26,  0.14, 0.46),  16, 0.34,  0.68, 0.28, 0.036, -0.04, -12, 0.22),
        ((-0.28,  0.20, 0.44), 156, 0.32,  0.66, 0.28, 0.035,  0.04,  14, 0.20),
        (( 0.00, -0.20, 0.58), 328, 0.30,  0.74, 0.24, 0.034, -0.03, -10, 0.24),
        ((-0.12, -0.14, 0.64),  95, 0.28,  0.72, 0.22, 0.034,  0.03,   8, 0.26),
    ]
    for origin, az_deg, reach, arch_h, drop_z, max_w, sway, roll_deg, v_start in blades_spec:
        _add_leaf_blade(
            bm_foliage, uv_fol, origin, math.radians(az_deg),
            reach, arch_h, drop_z, max_w, sway, math.radians(roll_deg), v_start, mat_idx=0,
        )

    for f in bm_foliage.faces:
        f.smooth = False
    m_foliage = bpy.data.meshes.new("ReedStemsAndBlades_mesh")
    bm_foliage.normal_update()
    bm_foliage.to_mesh(m_foliage)
    bm_foliage.free()
    m_foliage.materials.append(mat_blade)
    col.objects.link(bpy.data.objects.new("ReedStemsAndBlades", m_foliage))

    for f in bm_cat.faces:
        f.smooth = False
    m_cat = bpy.data.meshes.new("CattailHeads_mesh")
    bm_cat.normal_update()
    bm_cat.to_mesh(m_cat)
    bm_cat.free()
    m_cat.materials.append(mat_cattail)
    col.objects.link(bpy.data.objects.new("CattailHeads", m_cat))

    # Kiểm tra kích thước thực tế và đảm bảo min_z == 0.0
    all_pts = [ob.matrix_world @ v.co for ob in col.objects if ob.type == "MESH" for v in ob.data.vertices]
    xs = [p.x for p in all_pts]
    ys = [p.y for p in all_pts]
    zs = [p.z for p in all_pts]
    print(f"BBOX X={max(xs)-min(xs):.3f}m ({min(xs):.3f}..{max(xs):.3f}), Y={max(ys)-min(ys):.3f}m ({min(ys):.3f}..{max(ys):.3f}), Z={max(zs)-min(zs):.3f}m (min_z={min(zs):.4f}, max_z={max(zs):.3f})")

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "oasis_reed_clump.blend"))
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "oasis_reed_clump.glb"),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
    )
    print("DONE oasis_reed_clump")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
