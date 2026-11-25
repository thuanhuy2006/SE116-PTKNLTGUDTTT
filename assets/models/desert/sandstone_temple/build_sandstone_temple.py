"""
Tạo asset 3D: Đền Cổ Sa Thạch Quy Mô Lớn Kiểu Cổng Pylon Ai Cập (Sandstone Temple)
Thư mục nguồn: assets/models/desert/sandstone_temple/
Đầu ra:
  - tex_temple_sandstone.png      (512x512 khối đá sa thạch xếp mạch vữa & rỗ cát phong hóa)
  - tex_temple_sandstone_dark.png (512x512 đá sa thạch sẫm màu cho bệ, phào, diềm & mảng sứt)
  - tex_temple_relief.png         (512x512 băng phù điêu chữ tượng hình & hoa văn sen Ai Cập)
  - tex_temple_gold.png           (512x512 đồng vàng cổ rèn búa cho Đĩa Mặt Trời Có Cánh & vòng cột)
  - sandstone_temple.blend
  - sandstone_temple.glb
Quy ước:
  - Blender min_z = 0.0 (Godot min_y = 0.0), tâm tại X=0, Y=0.
  - Mặt tiền hướng Blender -Y (khi export_yup=True thành Godot +Z, hướng ra đón người chơi).
  - Kích thước mục tiêu (Godot X × Y × Z): ~18.4m rộng × ~11.2m cao × ~13.6m sâu.
"""
import hashlib
import math
import os
import subprocess
import sys
import numpy as np

try:
    import bpy
    import bmesh
    from mathutils import Vector, Matrix
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    from PIL import Image, ImageDraw
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def _noise_grid(h, w, scale, seed):
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    grid[-1, :] = grid[0, :]
    grid[:, -1] = grid[:, 0]
    pil_l = Image.fromarray((grid * 255).astype(np.uint8), mode="L")
    resized = pil_l.resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(resized, dtype=np.float32) / 255.0


def _draw_crack(draw, pts, width, dark_col, hi_col, seed):
    rng = np.random.default_rng(seed)
    draw.line([(x + 2, y + 2) for (x, y) in pts], fill=hi_col, width=max(1, width - 1))
    draw.line(pts, fill=dark_col, width=width)
    for px, py in pts[1:-1]:
        ang = float(rng.uniform(-math.pi, math.pi))
        blen = float(rng.uniform(14.0, 32.0))
        ex = int(px + math.cos(ang) * blen)
        ey = int(py + math.sin(ang) * blen)
        draw.line([(px, py), (ex, ey)], fill=dark_col, width=max(1, width - 1))


def generate_textures():
    S = 512

    # 1. tex_temple_sandstone.png: Đá sa thạch xếp mạch cổ điển ấm vàng rỗ cát
    n_macro = _noise_grid(S, S, 64, 1101)
    n_mid = _noise_grid(S, S, 16, 1102)
    n_fine = _noise_grid(S, S, 4, 1103)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = 0.80 + (n_macro - 0.5) * 0.12 + (n_mid - 0.5) * 0.08 + (n_fine - 0.5) * 0.05
    arr[..., 1] = 0.64 + (n_macro - 0.5) * 0.10 + (n_mid - 0.5) * 0.07 + (n_fine - 0.5) * 0.04
    arr[..., 2] = 0.42 + (n_macro - 0.5) * 0.07 + (n_mid - 0.5) * 0.05 + (n_fine - 0.5) * 0.03
    stone_img = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(stone_img, "RGBA")
    rng = np.random.default_rng(1110)

    rows = 8
    row_h = S // rows
    for ri in range(rows):
        y0, y1 = ri * row_h, (ri + 1) * row_h
        offset = (ri % 2) * (S // 6)
        cols = 3
        col_w = S // cols
        for ci in range(-1, cols + 1):
            x0, x1 = ci * col_w + offset, (ci + 1) * col_w + offset
            if x1 <= 0 or x0 >= S:
                continue
            bx0, bx1 = max(0, x0), min(S, x1)
            if bx1 - bx0 <= 8:
                continue
            shade = int(rng.integers(-16, 17))
            sd.rectangle([bx0 + 3, y0 + 3, bx1 - 3, y1 - 3], fill=(max(0, min(255, 206 + shade)), max(0, min(255, 165 + shade)), max(0, min(255, 108 + shade // 2)), 48))
            sd.line([(bx0 + 3, y0 + 3), (bx1 - 4, y0 + 3)], fill=(248, 224, 176, 115), width=2)
            sd.line([(bx0 + 3, y1 - 4), (bx1 - 3, y1 - 4)], fill=(102, 72, 38, 125), width=3)
            sd.rectangle([bx0, y0, bx1, y0 + 3], fill=(86, 60, 32, 185))
            if x0 >= 0:
                sd.rectangle([x0, y0, min(S, x0 + 3), y1], fill=(86, 60, 32, 185))
            if rng.integers(0, 4) == 0 and bx1 - bx0 > 40:
                cx = int(rng.integers(bx0 + 18, bx1 - 18))
                _draw_crack(sd, [(cx, y0 + 8), (cx + int(rng.integers(-10, 11)), (y0 + y1) // 2), (cx + int(rng.integers(-14, 15)), y1 - 8)], 2, (90, 62, 32, 155), (242, 214, 165, 95), 1200 + ri * 20 + ci)

    stone_path = os.path.join(OUT_DIR, "tex_temple_sandstone.png")
    stone_img.save(stone_path)

    # 2. tex_temple_sandstone_dark.png: Đá sa thạch sẫm màu phào chỉ, bệ thềm, góc sứt
    darr = np.zeros((S, S, 3), dtype=np.float32)
    darr[..., 0] = 0.62 + (n_macro - 0.5) * 0.11 + (n_mid - 0.5) * 0.08 + (n_fine - 0.5) * 0.05
    darr[..., 1] = 0.47 + (n_macro - 0.5) * 0.09 + (n_mid - 0.5) * 0.06 + (n_fine - 0.5) * 0.04
    darr[..., 2] = 0.30 + (n_macro - 0.5) * 0.06 + (n_mid - 0.5) * 0.04 + (n_fine - 0.5) * 0.03
    dark_img = Image.fromarray(np.clip(darr * 255, 0, 255).astype(np.uint8), mode="RGB")
    dd = ImageDraw.Draw(dark_img, "RGBA")
    for y_band in range(0, S, 64):
        dd.line([(0, y_band), (S, y_band)], fill=(58, 40, 22, 165), width=3)
        dd.line([(0, y_band + 3), (S, y_band + 3)], fill=(210, 174, 124, 90), width=2)
    for _ in range(180):
        px, py = int(rng.integers(0, S)), int(rng.integers(0, S))
        pr = int(rng.integers(2, 5))
        dd.ellipse([px - pr, py - pr, px + pr, py + pr], fill=(74, 52, 28, 70))
    dark_path = os.path.join(OUT_DIR, "tex_temple_sandstone_dark.png")
    dark_img.save(dark_path)

    # 3. tex_temple_relief.png: Băng phù điêu chữ tượng hình & họa tiết Ai Cập khắc chìm
    rarr = arr.copy() * 0.90
    relief_img = Image.fromarray(np.clip(rarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    rd = ImageDraw.Draw(relief_img, "RGBA")
    rd.rectangle([0, 0, S, 24], fill=(92, 64, 34, 210))
    rd.rectangle([0, S - 24, S, S], fill=(92, 64, 34, 210))
    rd.rectangle([0, 26, S, 36], fill=(186, 146, 72, 185))
    rd.rectangle([0, S - 36, S, S - 26], fill=(186, 146, 72, 185))
    # Ô phù điêu tuần hoàn Ankh / Mắt Horus / Bông sen / Rắn hổ mang cách điệu
    glyph_w = 64
    for gi in range(S // glyph_w):
        gx = gi * glyph_w + 8
        gw = glyph_w - 16
        gy0, gy1 = 56, S - 56
        cx = gx + gw // 2
        cy = (gy0 + gy1) // 2
        rd.rectangle([gx, gy0, gx + gw, gy1], outline=(88, 60, 30, 195), width=4)
        kind = gi % 4
        if kind == 0:  # Ankh
            rd.ellipse([cx - 12, gy0 + 24, cx + 12, gy0 + 60], outline=(76, 52, 24, 220), width=5)
            rd.line([(cx - 16, gy0 + 78), (cx + 16, gy0 + 78)], fill=(76, 52, 24, 220), width=5)
            rd.line([(cx, gy0 + 60), (cx, gy1 - 24)], fill=(76, 52, 24, 220), width=5)
        elif kind == 1:  # Đĩa Mặt Trời & Chim / Cánh
            rd.ellipse([cx - 14, cy - 18, cx + 14, cy + 10], fill=(198, 154, 62, 210), outline=(76, 52, 24, 220), width=3)
            rd.polygon([(cx - 20, cy + 16), (cx, cy + 6), (cx + 20, cy + 16), (cx, cy + 30)], fill=(96, 66, 32, 200))
        elif kind == 2:  # Đài Sen 3 cánh
            rd.polygon([(cx, gy0 + 28), (cx - 16, cy + 40), (cx + 16, cy + 40)], outline=(76, 52, 24, 220), fill=(154, 118, 68, 130))
            rd.line([(cx, cy + 40), (cx, gy1 - 20)], fill=(76, 52, 24, 220), width=5)
        else:  # Sóng nước & Cartouche hoàng gia
            rd.rounded_rectangle([cx - 14, gy0 + 24, cx + 14, gy1 - 24], radius=12, outline=(192, 148, 60, 220), width=4)
            rd.line([(cx - 8, cy - 20), (cx + 8, cy - 20)], fill=(76, 52, 24, 210), width=4)
            rd.line([(cx - 8, cy + 20), (cx + 8, cy + 20)], fill=(76, 52, 24, 210), width=4)
    relief_path = os.path.join(OUT_DIR, "tex_temple_relief.png")
    relief_img.save(relief_path)

    # 4. tex_temple_gold.png: Đồng vàng Ai Cập chạm búa cổ
    gn1 = _noise_grid(S, S, 32, 1181)
    gn2 = _noise_grid(S, S, 8, 1182)
    garr = np.zeros((S, S, 3), dtype=np.float32)
    garr[..., 0] = 0.84 + (gn1 - 0.5) * 0.12 + (gn2 - 0.5) * 0.06
    garr[..., 1] = 0.66 + (gn1 - 0.5) * 0.10 + (gn2 - 0.5) * 0.05
    garr[..., 2] = 0.24 + (gn1 - 0.5) * 0.06 + (gn2 - 0.5) * 0.03
    gold_img = Image.fromarray(np.clip(garr * 255, 0, 255).astype(np.uint8), mode="RGB")
    gd = ImageDraw.Draw(gold_img, "RGBA")
    for y_l in range(0, S, 32):
        gd.line([(0, y_l), (S, y_l)], fill=(120, 82, 22, 115), width=2)
    gold_path = os.path.join(OUT_DIR, "tex_temple_gold.png")
    gold_img.save(gold_path)

    return stone_path, dark_path, relief_path, gold_path


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_temple_sandstone.png"),
        os.path.join(OUT_DIR, "tex_temple_sandstone_dark.png"),
        os.path.join(OUT_DIR, "tex_temple_relief.png"),
        os.path.join(OUT_DIR, "tex_temple_gold.png"),
    )


def make_tex_mat(name, img_path, roughness=0.88, metallic=0.0, tint=(0.82, 0.67, 0.45, 1.0)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path)
    tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.20 if metallic < 0.1 else 0.55
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def _set_mat(verts, mat_idx):
    seen = set()
    for v in verts:
        for f in v.link_faces:
            if f not in seen:
                seen.add(f)
                f.material_index = mat_idx


def add_box(bm, center, size_xyz, mat_idx=0, rot_euler=(0.0, 0.0, 0.0), bevel=0.0):
    sx, sy, sz = size_xyz
    xf = (
        Matrix.Translation(center)
        @ Matrix.Rotation(rot_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_euler[0], 4, "X")
        @ Matrix.Diagonal((sx, sy, sz, 1.0))
    )
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    bmesh.ops.transform(bm, matrix=xf, verts=vs)
    _set_mat(vs, mat_idx)
    if bevel > 0.0:
        edges = list({e for v in vs for e in v.link_edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx
        return [v for v in bev.get("verts", []) if v.is_valid]
    return vs


def add_tapered_box(bm, center_xy, z0, z1, size0_xy, size1_xy, mat_idx=0):
    """Khối lăng trụ chữ nhật vát chéo 4 mặt theo kiểu Pylon Ai Cập."""
    cx, cy = center_xy
    hx0, hy0 = size0_xy[0] * 0.5, size0_xy[1] * 0.5
    hx1, hy1 = size1_xy[0] * 0.5, size1_xy[1] * 0.5
    pts0 = [(cx - hx0, cy - hy0, z0), (cx + hx0, cy - hy0, z0), (cx + hx0, cy + hy0, z0), (cx - hx0, cy + hy0, z0)]
    pts1 = [(cx - hx1, cy - hy1, z1), (cx + hx1, cy - hy1, z1), (cx + hx1, cy + hy1, z1), (cx - hx1, cy + hy1, z1)]
    v0 = [bm.verts.new(Vector(p)) for p in pts0]
    v1 = [bm.verts.new(Vector(p)) for p in pts1]
    faces = [
        bm.faces.new(list(reversed(v0))),
        bm.faces.new(v1),
    ]
    for i in range(4):
        ni = (i + 1) % 4
        faces.append(bm.faces.new([v0[i], v0[ni], v1[ni], v1[i]]))
    for f in faces:
        f.material_index = mat_idx
    return v0 + v1


def add_pyramidion(bm, center_xy, z0, z1, size_xy, mat_idx=0):
    cx, cy = center_xy
    hx, hy = size_xy[0] * 0.5, size_xy[1] * 0.5
    base = [
        bm.verts.new(Vector((cx - hx, cy - hy, z0))),
        bm.verts.new(Vector((cx + hx, cy - hy, z0))),
        bm.verts.new(Vector((cx + hx, cy + hy, z0))),
        bm.verts.new(Vector((cx - hx, cy + hy, z0))),
    ]
    apex = bm.verts.new(Vector((cx, cy, z1)))
    faces = [bm.faces.new(list(reversed(base)))]
    for i in range(4):
        ni = (i + 1) % 4
        faces.append(bm.faces.new([base[i], base[ni], apex]))
    for f in faces:
        f.material_index = mat_idx


def add_lofted_poly_z(bm, ring_specs, segments=12, mat_idx=0):
    """Tạo cột/khối tròn đa giác gồm nhiều tầng (z, rx, ry)."""
    cx, cy, tiers = ring_specs[0], ring_specs[1], ring_specs[2]
    rings = []
    for z, rx, ry in tiers:
        ring = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments
            ring.append(bm.verts.new(Vector((cx + math.cos(ang) * rx, cy + math.sin(ang) * ry, z))))
        rings.append(ring)
    faces = [
        bm.faces.new(list(reversed(rings[0]))),
        bm.faces.new(rings[-1]),
    ]
    for ri in range(len(rings) - 1):
        a, b = rings[ri], rings[ri + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            faces.append(bm.faces.new([a[i], a[ni], b[ni], b[i]]))
    for f in faces:
        f.material_index = mat_idx


def add_lotus_column(bm, cx, cy, z_floor, SAND, DARK, GOLD):
    """Cột hoa sen Ai Cập lớn: đế bát giác, thân khía 12 cạnh, cổ đồng vàng, đầu cột nụ sen xòe."""
    # Đế cột tròn/đa giác 2 bậc
    add_lofted_poly_z(bm, (cx, cy, [(z_floor, 0.92, 0.92), (z_floor + 0.18, 0.88, 0.88), (z_floor + 0.34, 0.72, 0.72)]), segments=12, mat_idx=DARK)
    # Thân cột vát nhẹ có rãnh & nở bụng dưới kiểu cột hoa giấy Ai Cập
    shaft_tiers = [
        (z_floor + 0.34, 0.62, 0.62),
        (z_floor + 0.90, 0.68, 0.68),
        (z_floor + 3.80, 0.56, 0.56),
        (z_floor + 4.10, 0.50, 0.50),
    ]
    add_lofted_poly_z(bm, (cx, cy, shaft_tiers), segments=12, mat_idx=SAND)
    # 3 vòng cổ đồng vàng
    add_lofted_poly_z(bm, (cx, cy, [(z_floor + 3.82, 0.58, 0.58), (z_floor + 4.02, 0.58, 0.58)]), segments=12, mat_idx=GOLD)
    # Đầu cột hoa sen nở xòe
    cap_tiers = [
        (z_floor + 4.08, 0.52, 0.52),
        (z_floor + 4.55, 0.86, 0.86),
        (z_floor + 4.92, 0.92, 0.92),
        (z_floor + 5.08, 0.80, 0.80),
    ]
    add_lofted_poly_z(bm, (cx, cy, cap_tiers), segments=12, mat_idx=DARK)
    # Khối Abacus vuông đỡ xà trên đầu cột
    add_box(bm, (cx, cy, z_floor + 5.20), (1.36, 1.36, 0.28), mat_idx=SAND, bevel=0.03)


def apply_triplanar_uvs(bm, scale=0.22):
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def _hash_offset(x, y, z, amp, seed):
    key = f"{seed}:{round(x, 3):.3f},{round(y, 3):.3f},{round(z, 3):.3f}".encode("utf-8")
    digest = hashlib.blake2b(key, digest_size=6).digest()
    u0 = int.from_bytes(digest[0:2], "little") / 65535.0
    u1 = int.from_bytes(digest[2:4], "little") / 65535.0
    u2 = int.from_bytes(digest[4:6], "little") / 65535.0
    return ((u0 * 2.0 - 1.0) * amp, (u1 * 2.0 - 1.0) * amp, (u2 * 2.0 - 1.0) * amp)


def build_temple():
    stone_p, dark_p, relief_p, gold_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    SAND, DARK, RELIEF, GOLD = 0, 1, 2, 3
    mat_sand = make_tex_mat("mat_temple_sandstone", stone_p, roughness=0.88, metallic=0.0, tint=(0.82, 0.66, 0.44, 1.0))
    mat_dark = make_tex_mat("mat_temple_sandstone_dark", dark_p, roughness=0.90, metallic=0.0, tint=(0.64, 0.49, 0.31, 1.0))
    mat_relief = make_tex_mat("mat_temple_relief", relief_p, roughness=0.85, metallic=0.0, tint=(0.78, 0.62, 0.40, 1.0))
    mat_gold = make_tex_mat("mat_temple_gold", gold_p, roughness=0.38, metallic=0.72, tint=(0.86, 0.68, 0.28, 1.0))

    bm = bmesh.new()

    # ------------------------------------------------------------------
    # 1. NỀN BỆ ĐỀN 2 BẬC & CẦU THANG LỚN PHÍA NAM (-Y)
    #    Tổng phủ: X in [-9.2, +9.2] (18.4m), Y in [-6.8, +6.8] (13.6m)
    # ------------------------------------------------------------------
    # Tầng dưới: z = [0.00, 0.45m], y in [-6.45, +6.65], đỡ trọn 2 Trụ Obelisk tiền sảnh
    add_box(bm, (0.0, 0.10, 0.225), (18.40, 13.10, 0.45), mat_idx=DARK, bevel=0.04)
    # Tầng sân trên (nền đi bộ chính trong đền): z = [0.45, 0.90m], y in [-4.80, +6.20]
    add_box(bm, (0.0, 0.70, 0.675), (17.20, 11.00, 0.45), mat_idx=SAND, bevel=0.03)

    # Cầu thang nghi lễ chính (4 bậc rời không chồng mặt coplanar, rộng 6.0m, leo mượt từ y=-7.20 lên y=-4.80)
    stair_specs = [
        (-7.20, -6.58, 0.24, DARK),
        (-6.60, -5.98, 0.48, SAND),
        (-6.00, -5.38, 0.70, DARK),
        (-5.40, -4.79, 0.89, SAND),
    ]
    for y_f, y_b, step_top, s_mat in stair_specs:
        yc = (y_f + y_b) * 0.5
        yd = y_b - y_f
        add_box(bm, (0.0, yc, step_top * 0.5), (6.00, yd, step_top), mat_idx=s_mat, bevel=0.02)

    # Lan can bậc thang dốc 2 bên + khối trụ đầu cầu thang
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 3.30, -6.00, 0.55), (0.62, 2.45, 1.10), mat_idx=DARK, bevel=0.04)
        add_box(bm, (sx * 3.30, -6.88, 0.72), (0.76, 0.76, 0.24), mat_idx=SAND, bevel=0.03)
        # Đài lửa sa thạch trang trí ở 2 trụ đầu thang
        add_lofted_poly_z(bm, (sx * 3.30, -6.88, [(0.84, 0.34, 0.34), (1.12, 0.44, 0.44), (1.22, 0.38, 0.38)]), segments=8, mat_idx=DARK)
        add_lofted_poly_z(bm, (sx * 3.30, -6.88, [(1.12, 0.45, 0.45), (1.18, 0.45, 0.45)]), segments=8, mat_idx=GOLD)

    # 2 Trụ Obelisk canh gác tiền sảnh (nằm gọn trên mặt phẳng tier 1, không thò ra mép trước)
    for sx in (-1.0, 1.0):
        ox, oy = sx * 5.65, -5.58
        add_box(bm, (ox, oy, 0.70), (1.42, 1.42, 0.52), mat_idx=DARK, bevel=0.04)
        add_tapered_box(bm, (ox, oy), 0.96, 3.85, (0.94, 0.94), (0.58, 0.58), mat_idx=SAND)
        add_box(bm, (ox, oy, 2.45), (0.82, 0.82, 0.44), mat_idx=RELIEF)
        add_pyramidion(bm, (ox, oy), 3.85, 4.62, (0.62, 0.62), mat_idx=GOLD)

    # ------------------------------------------------------------------
    # 2. CẶP THÁP PYLON HOÀNH TRÁNG (RỘNG 16.8m, CAO TỚI 11.15m)
    #    Chừa lối vào ở giữa x in [-2.70, +2.70] (5.4m thông thủy)
    # ------------------------------------------------------------------
    pylon_y = -3.15
    for sx in (-1.0, 1.0):
        px = sx * 5.55
        # Chân bệ tháp Pylon nổi nhẹ + đai đáy tối
        add_box(bm, (px, pylon_y, 1.15), (5.85, 3.25, 0.50), mat_idx=DARK, bevel=0.04)
        # Thân tháp Pylon vát nghiêng 2 tầng (battered Egyptian pylon)
        add_tapered_box(bm, (px, pylon_y), 1.40, 5.80, (5.65, 3.05), (5.25, 2.68), mat_idx=SAND)
        add_tapered_box(bm, (px, pylon_y), 5.80, 9.85, (5.25, 2.68), (4.82, 2.28), mat_idx=SAND)
        # 2 băng phù điêu khắc chìm vòng quanh thân Pylon
        add_tapered_box(bm, (px, pylon_y), 4.65, 5.65, (5.38, 2.82), (5.30, 2.74), mat_idx=RELIEF)
        add_tapered_box(bm, (px, pylon_y), 8.20, 9.20, (5.00, 2.46), (4.92, 2.38), mat_idx=RELIEF)
        # 2 khung hốc cột cờ nghi lễ áp sát mặt nghiêng Pylon (-Y)
        slope_x = -math.atan2(0.385, 8.45)
        for nx_off in (-1.15, 1.15):
            nx = px + nx_off
            ny = pylon_y - 1.38
            add_box(bm, (nx, ny, 5.15), (0.64, 0.22, 6.40), mat_idx=DARK, rot_euler=(slope_x, 0.0, 0.0), bevel=0.025)
            add_box(bm, (nx, pylon_y - 1.54, 2.05), (0.76, 0.30, 0.44), mat_idx=DARK, bevel=0.03)
            add_box(bm, (nx, pylon_y - 1.28, 7.85), (0.74, 0.28, 0.34), mat_idx=GOLD, bevel=0.02)
        # Phào Torus & Diềm Mái Cavetto loe đặc trưng Ai Cập (z = 9.85 -> 10.85)
        add_box(bm, (px, pylon_y, 9.88), (5.05, 2.52, 0.24), mat_idx=DARK, bevel=0.04)
        add_tapered_box(bm, (px, pylon_y), 10.00, 10.75, (4.88, 2.36), (5.56, 3.02), mat_idx=DARK)
        # Lan can đỉnh tháp + vài mảng đá phong hóa bất đối xứng trên đỉnh
        add_box(bm, (px, pylon_y, 10.95), (5.25, 2.75, 0.40), mat_idx=SAND, bevel=0.04)
        if sx < 0.0:
            add_box(bm, (px - 1.95, pylon_y - 1.05, 11.04), (0.95, 0.56, 0.34), mat_idx=DARK, bevel=0.03)
        else:
            add_box(bm, (px + 1.85, pylon_y + 0.95, 11.04), (1.05, 0.54, 0.34), mat_idx=DARK, bevel=0.03)

    # ------------------------------------------------------------------
    # 3. CỔNG VÒM TRUNG TÂM & ĐĨA MẶT TRỜI CÓ CÁNH (SUN DISK LINTEL)
    #    Rộng thông thủy ~4.7m, cao thông thủy 6.3m; trụ cổng ăn sâu vào thân Pylon để khít hoàn toàn khi vát chéo
    # ------------------------------------------------------------------
    for sx in (-1.0, 1.0):
        # Trụ đứng khung cửa mở rộng ăn sâu vào mép trong vát chéo của tháp Pylon (không hở khe V)
        add_box(bm, (sx * 2.86, pylon_y, 4.10), (1.08, 2.75, 6.45), mat_idx=DARK, bevel=0.03)
        add_box(bm, (sx * 2.52, pylon_y - 1.44, 4.10), (0.42, 0.16, 5.90), mat_idx=RELIEF)

    # Xà ngang cổng lớn (cắm sâu 2 đầu vào 2 Pylon)
    add_box(bm, (0.0, pylon_y, 7.65), (6.65, 2.85, 0.90), mat_idx=SAND, bevel=0.04)
    add_box(bm, (0.0, pylon_y, 8.20), (6.50, 2.95, 0.22), mat_idx=DARK, bevel=0.03)
    add_tapered_box(bm, (0.0, pylon_y), 8.31, 8.95, (6.20, 2.88), (6.65, 3.32), mat_idx=DARK)
    add_box(bm, (0.0, pylon_y, 9.05), (6.35, 3.00, 0.24), mat_idx=SAND, bevel=0.03)

    # ĐĨA MẶT TRỜI CÓ CÁNH 3D gắn nổi trên mặt tiền xà cổng (-Y)
    ly = pylon_y - 1.54
    lz = 7.72
    add_lofted_poly_z(bm, (0.0, ly, [(lz - 0.56, 0.56, 0.16), (lz + 0.56, 0.56, 0.16)]), segments=12, mat_idx=DARK)
    # Quả cầu Mặt Trời trung tâm + vòng rắn hổ mang
    uv_ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.52)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0.0, ly - 0.14, lz)) @ Matrix.Diagonal((1.0, 0.52, 1.0, 1.0)), verts=uv_ret["verts"])
    _set_mat(uv_ret["verts"], GOLD)
    for sx in (-1.0, 1.0):
        # Rắn Uraeus 2 bên đĩa Mặt Trời
        add_box(bm, (sx * 0.58, ly - 0.12, lz - 0.08), (0.16, 0.16, 0.52), mat_idx=GOLD, rot_euler=(0.0, sx * -0.18, 0.0), bevel=0.02)
        # Đôi cánh 3 tầng xòe dài 2 bên
        add_box(bm, (sx * 1.48, ly - 0.06, lz + 0.20), (1.72, 0.18, 0.24), mat_idx=GOLD, rot_euler=(0.0, sx * 0.06, 0.0), bevel=0.025)
        add_box(bm, (sx * 1.38, ly - 0.04, lz - 0.04), (1.46, 0.15, 0.20), mat_idx=RELIEF, rot_euler=(0.0, sx * 0.10, 0.0), bevel=0.02)
        add_box(bm, (sx * 1.24, ly - 0.02, lz - 0.24), (1.16, 0.13, 0.16), mat_idx=DARK, rot_euler=(0.0, sx * 0.14, 0.0), bevel=0.02)

    # ------------------------------------------------------------------
    # 4. SÂN TRONG HÀNH LANG CỘT HOA SEN & THÁNH ĐƯỜNG MỞ TRỜI
    #    y in [-2.6, +6.0] - tường bên ăn khít vào nửa sau Pylon để khít tuyệt đối, giữa lộ thiên
    # ------------------------------------------------------------------
    # Tường bao Tây (-X) & Đông (+X): kéo dài về phía trước tới y = -2.65 ăn khớp hoàn toàn vào tháp Pylon
    for sx in (-1.0, 1.0):
        wx = sx * 7.80
        add_tapered_box(bm, (wx, 1.75), 0.90, 6.20, (1.10, 8.80), (0.86, 8.60), mat_idx=SAND)
        add_box(bm, (wx, 1.75, 4.40), (0.98, 8.66, 0.86), mat_idx=RELIEF)
        add_tapered_box(bm, (wx, 1.75), 6.20, 6.72, (0.88, 8.62), (1.18, 8.88), mat_idx=DARK)
        # Trụ bổ tường ngoài giữ khối kiến trúc chắc khỏe
        for by in (-0.30, 2.25, 4.80):
            add_box(bm, (wx + sx * 0.56, by, 3.60), (0.36, 0.85, 5.30), mat_idx=DARK, bevel=0.03)

    # Tường hậu Bắc (+Y)
    add_tapered_box(bm, (0.0, 5.65), 0.90, 6.35, (16.70, 1.15), (16.45, 0.90), mat_idx=SAND)
    add_box(bm, (0.0, 5.65, 4.45), (16.55, 1.02, 0.92), mat_idx=RELIEF)
    add_tapered_box(bm, (0.0, 5.65), 6.35, 6.90, (16.45, 0.92), (16.78, 1.24), mat_idx=DARK)
    for bx in (-6.0, -3.0, 0.0, 3.0, 6.0):
        add_box(bm, (bx, 6.22, 3.65), (0.92, 0.36, 5.40), mat_idx=DARK, bevel=0.03)

    # 4 Cột Hoa Sen lớn chia 2 dãy hành lang Tây/Đông (chừa lối đi giữa rất rộng 7.6m!)
    for sx in (-1.0, 1.0):
        for cy in (0.45, 3.25):
            add_lotus_column(bm, sx * 4.55, cy, 0.90, SAND, DARK, GOLD)
        # Xà dọc hành lang & Mái đá che hành lang cánh (kéo nối khít vào thân Pylon tới y = -2.45)
        add_box(bm, (sx * 4.55, 1.60, 6.42), (1.12, 8.10, 0.56), mat_idx=SAND, bevel=0.03)
        add_box(bm, (sx * 6.18, 1.60, 6.62), (4.20, 8.50, 0.42), mat_idx=DARK, bevel=0.03)

    # ------------------------------------------------------------------
    # 5. BỆ THỜ NỘI ĐIỆN & BIA THẦN PHÍA SAU SẢNH (NƠI ĐẶT RƯƠNG DI VẬT)
    #    Mặt phẳng đỉnh bệ thờ ở z = 1.40m (y in [+2.80, +5.10], x in [-1.85, +1.85])
    # ------------------------------------------------------------------
    add_box(bm, (0.0, 3.95, 1.15), (3.80, 2.40, 0.50), mat_idx=DARK, bevel=0.04)
    add_box(bm, (0.0, 3.95, 1.38), (3.55, 2.15, 0.08), mat_idx=SAND, bevel=0.02)
    # 2 bậc bước lên bệ thờ (y = 2.0..2.75)
    add_box(bm, (0.0, 2.48, 1.025), (3.00, 0.58, 0.25), mat_idx=SAND, bevel=0.025)
    add_box(bm, (0.0, 2.68, 1.15), (2.75, 0.30, 0.50), mat_idx=DARK, bevel=0.02)
    # 2 trụ góc vàng đồng trên bệ thờ (không chắn rương chính giữa)
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 1.72, 4.82, 1.65), (0.38, 0.38, 0.95), mat_idx=GOLD, bevel=0.02)

    # Bia Thần & Cửa Giả Ai Cập gắn vào tường hậu Bắc (x in [-2.4, +2.4], y ~ 5.05)
    add_box(bm, (0.0, 5.05, 3.60), (4.60, 0.56, 5.20), mat_idx=DARK, bevel=0.04)
    add_box(bm, (0.0, 4.92, 3.45), (3.60, 0.28, 4.20), mat_idx=RELIEF)
    add_box(bm, (0.0, 4.90, 5.42), (3.90, 0.42, 0.42), mat_idx=GOLD, bevel=0.03)
    # Đĩa Mặt Trời vàng nhỏ phía trên Bia Thần nội điện
    stela_orb = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.36)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0.0, 4.78, 5.42)) @ Matrix.Diagonal((1.0, 0.45, 1.0, 1.0)), verts=stela_orb["verts"])
    _set_mat(stela_orb["verts"], GOLD)

    # Hoàn thiện khối hình, UV triplanar & chỉnh nhẹ cạnh gồ ghề phong hóa tự nhiên
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_triplanar_uvs(bm, scale=0.20)

    # Băm phong hóa siêu nhẹ chỉ ở tầng trên cao > 9.5m (không làm lệch sàn bước hay bậc thang)
    for v in bm.verts:
        if v.co.z > 9.65 and abs(v.co.x) > 3.2:
            dx, dy, dz = _hash_offset(v.co.x, v.co.y, v.co.z, 0.035, 1301)
            v.co.x += dx
            v.co.y += dy
            v.co.z += dz

    mesh = bpy.data.meshes.new("SandstoneTemple_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    for m in (mat_sand, mat_dark, mat_relief, mat_gold):
        mesh.materials.append(m)

    obj = bpy.data.objects.new("SandstoneTemple", mesh)
    col.objects.link(obj)
    for poly in obj.data.polygons:
        poly.use_smooth = False

    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    zs = [v.co.z for v in obj.data.vertices]
    cx = (min(xs) + max(xs)) * 0.5
    cy = (min(ys) + max(ys)) * 0.5
    min_z = min(zs)
    for v in obj.data.vertices:
        v.co.x -= cx
        v.co.y -= cy
        v.co.z -= min_z
    obj.data.update()

    blend_path = os.path.join(OUT_DIR, "sandstone_temple.blend")
    glb_path = os.path.join(OUT_DIR, "sandstone_temple.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
    )
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print(f"DONE sandstone_temple ({len(obj.data.polygons)} polys, {tris} tris) -> {glb_path}")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build_temple()
