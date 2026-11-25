"""
Tạo asset 3D: Tượng Đại Nhân Sư Giza cổ đại (Pyramid Sphinx - nứt vỡ & phong hóa)
Thư mục nguồn: assets/models/desert/pyramid_sphinx/
Đầu ra:
  - tex_sphinx_limestone.png  (512x512 đá vôi/sa thạch Giza phân tầng, rỗ cát & nứt nhánh sắc nét)
  - tex_sphinx_base_stone.png (512x512 đá khối sa thạch bệ cũ nứt mẻ bất đều)
  - tex_sphinx_crack.png      (512x512 đá khe nứt sậm thô ráp cho khe nứt & mảng sứt 3D)
  - pyramid_sphinx.blend
  - pyramid_sphinx.glb
Quy ước: min_z = 0.0 (Godot min_y = 0.0), mặt trước hướng +Y (sang GLB Y-up thành Godot -Z).
Kích thước mục tiêu: rộng ~6.0m (X) × dài ~16.0m (Y Blender / Z Godot) × cao ~7.0m (Z Blender / Y Godot).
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
    from PIL import Image, ImageDraw, ImageFilter
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def _noise_grid(h, w, scale, seed):
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    # Ép biên lặp tuần hoàn (seamless) để không lộ vết nối ô UV trên lưng và sườn tượng
    grid[-1, :] = grid[0, :]
    grid[:, -1] = grid[:, 0]
    pil_l = Image.fromarray((grid * 255).astype(np.uint8), mode="L")
    resized = pil_l.resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(resized, dtype=np.float32) / 255.0


def _draw_branching_crack(draw, pts, width, seed):
    """Vẽ vết nứt phân nhánh sắc cạnh kèm viền sáng cạnh vỡ tạo chiều sâu cắt vào đá."""
    rng = np.random.default_rng(seed)
    hi_pts = [(x + 2, y + 2) for (x, y) in pts]
    draw.line(hi_pts, fill=(238, 210, 162, 135), width=max(1, width - 1))
    draw.line(pts, fill=(76, 52, 28, 195), width=width)
    for i in range(1, len(pts) - 1):
        px, py = pts[i]
        ang = float(rng.uniform(-math.pi, math.pi))
        blen = float(rng.uniform(14.0, 34.0))
        mx = int(px + math.cos(ang) * blen * 0.5 + rng.integers(-4, 5))
        my = int(py + math.sin(ang) * blen * 0.5 + rng.integers(-4, 5))
        ex = int(px + math.cos(ang) * blen)
        ey = int(py + math.sin(ang) * blen)
        draw.line([(px + 1, py + 1), (mx + 1, my + 1), (ex + 1, ey + 1)], fill=(232, 200, 150, 95), width=1)
        draw.line([(px, py), (mx, my), (ex, ey)], fill=(86, 58, 32, 175), width=max(1, width - 1))


def generate_textures():
    S = 512

    # 1. tex_sphinx_limestone.png: Đá vôi / sa thạch Giza seamless phân tầng, rỗ cát & nứt tự nhiên
    n_macro = _noise_grid(S, S, 64, 701)
    n_mid = _noise_grid(S, S, 16, 702)
    n_fine = _noise_grid(S, S, 4, 703)
    n_patch = _noise_grid(S, S, 32, 704)

    yy = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]
    strata = (
        0.52 * np.sin(yy * 2.0 * np.pi * 6.0 + n_macro * 1.1)
        + 0.30 * np.sin(yy * 2.0 * np.pi * 15.0 + n_mid * 0.8)
        + 0.18 * np.sin(yy * 2.0 * np.pi * 32.0 + n_fine * 0.35)
    )
    band_dark = np.clip(-strata, 0.0, 1.0) ** 1.45
    spall = np.clip(n_patch - 0.62, 0.0, 1.0) * 1.1

    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = 0.80 + (n_macro - 0.5) * 0.09 + (n_mid - 0.5) * 0.06 + (n_fine - 0.5) * 0.05 - band_dark * 0.17 - spall * 0.12
    arr[..., 1] = 0.65 + (n_macro - 0.5) * 0.08 + (n_mid - 0.5) * 0.05 + (n_fine - 0.5) * 0.04 - band_dark * 0.15 - spall * 0.11
    arr[..., 2] = 0.43 + (n_macro - 0.5) * 0.06 + (n_mid - 0.5) * 0.04 + (n_fine - 0.5) * 0.03 - band_dark * 0.11 - spall * 0.08

    lime_img = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), mode="RGB")
    lime_img = lime_img.filter(ImageFilter.SMOOTH)
    ld = ImageDraw.Draw(lime_img, "RGBA")

    rng = np.random.default_rng(707)

    # Mảng đá bong tróc loang nhẹ bất quy tắc (tránh sát biên 0/S để seamless)
    for _ in range(24):
        cx = int(rng.integers(45, S - 45))
        cy = int(rng.integers(45, S - 45))
        poly = []
        for k in range(6):
            ang = k * (math.pi / 3.0) + float(rng.uniform(-0.25, 0.25))
            rad = float(rng.uniform(12.0, 30.0))
            poly.append((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad * 0.65))
        is_light = bool(rng.integers(0, 2))
        col = (224, 192, 138, 52) if is_light else (112, 80, 44, 58)
        ld.polygon(poly, fill=col)

    # Vệt ố chảy đứng dưới các lớp đá cổ
    for _ in range(28):
        sx = int(rng.integers(24, S - 24))
        sy = int(rng.integers(24, S - 80))
        slen = int(rng.integers(22, 60))
        sw = int(rng.integers(3, 7))
        ld.rectangle([sx, sy, sx + sw, min(S - 12, sy + slen)], fill=(96, 68, 36, 42))

    # Đường rãnh tầng đá ngang tự nhiên
    for row_y in (42, 94, 152, 214, 276, 338, 404, 464):
        pts = []
        for x in range(0, S + 24, 24):
            dy = 0 if (x == 0 or x >= S) else int(rng.integers(-4, 5))
            pts.append((x, row_y + dy))
        ld.line(pts, fill=(84, 58, 30, 145), width=3)
        ld.line([(px, py + 2) for px, py in pts], fill=(242, 214, 162, 105), width=2)

    # Hốc rỗ phong hóa gió cát
    for _ in range(380):
        px = int(rng.integers(8, S - 8))
        py = int(rng.integers(8, S - 8))
        rx = int(rng.integers(2, 7))
        ry = int(rng.integers(1, 4))
        ld.ellipse([px - rx, py - ry, px + rx, py + ry], fill=(78, 54, 28, 86))

    # Vài đường nứt mảnh bất đối xứng trên bề mặt đá (để vết nứt 3D làm mảng chính, tránh họa tiết lặp đều)
    crack_paths = [
        [(62, 46), (86, 84), (78, 126), (102, 162)],
        [(312, 92), (332, 136), (324, 178)],
        [(168, 268), (192, 314), (182, 356)],
        [(396, 318), (374, 368), (388, 418)],
    ]
    for idx, cpts in enumerate(crack_paths):
        _draw_branching_crack(ld, cpts, width=2, seed=720 + idx)

    lime_path = os.path.join(OUT_DIR, "tex_sphinx_limestone.png")
    lime_img.save(lime_path)

    # 2. tex_sphinx_base_stone.png: Đá khối bệ cũ, lệch tông giữa các khối & sứt nứt góc viên đá
    bn1 = _noise_grid(S, S, 32, 711)
    bn2 = _noise_grid(S, S, 8, 712)
    bn3 = _noise_grid(S, S, 4, 713)
    barr = np.zeros((S, S, 3), dtype=np.float32)
    barr[..., 0] = 0.73 + (bn1 - 0.5) * 0.12 + (bn2 - 0.5) * 0.06 + (bn3 - 0.5) * 0.04
    barr[..., 1] = 0.58 + (bn1 - 0.5) * 0.10 + (bn2 - 0.5) * 0.05 + (bn3 - 0.5) * 0.03
    barr[..., 2] = 0.38 + (bn1 - 0.5) * 0.07 + (bn2 - 0.5) * 0.04 + (bn3 - 0.5) * 0.02

    base_img = Image.fromarray(np.clip(barr * 255, 0, 255).astype(np.uint8), mode="RGB")
    base_img = base_img.filter(ImageFilter.SMOOTH)
    bd = ImageDraw.Draw(base_img, "RGBA")

    rows = [0, 128, 256, 384, 512]
    offsets = [0, 84, 36, 128]
    brng = np.random.default_rng(740)
    for ri in range(len(rows) - 1):
        y0, y1 = rows[ri], rows[ri + 1]
        step_x = 170 if ri % 2 == 0 else 160
        for x0 in range(-offsets[ri], S + step_x, step_x):
            bx0, bx1 = x0, x0 + step_x
            shade = ((ri * 41 + x0 * 23) % 44) - 22
            tint = (
                max(0, min(255, 182 + shade)),
                max(0, min(255, 142 + shade)),
                max(0, min(255, 92 + shade // 2)),
                65,
            )
            bd.rectangle([bx0 + 5, y0 + 5, bx1 - 5, y1 - 5], fill=tint)
            bd.line([(bx0 + 5, y0 + 5), (bx1 - 6, y0 + 5)], fill=(242, 212, 162, 145), width=3)
            bd.line([(bx0 + 5, y1 - 5), (bx1 - 5, y1 - 5)], fill=(92, 64, 34, 165), width=4)
            # Mạch vữa dày & sứt cạnh
            bd.rectangle([bx0, y0, bx1, y0 + 4], fill=(64, 44, 22, 220))
            bd.rectangle([bx0, y0, bx0 + 4, y1], fill=(64, 44, 22, 220))
            # Góc viên bị mẻ sậm
            if bx0 >= 0 and bx1 <= S:
                bd.polygon([(bx0 + 4, y0 + 4), (bx0 + 22, y0 + 4), (bx0 + 4, y0 + 20)], fill=(76, 52, 26, 150))
            # Vết nứt chéo trên một số viên đá
            if int(brng.integers(0, 3)) == 0:
                cx0 = max(4, bx0 + 26)
                cy0 = y0 + 18
                cx1 = min(S - 4, cx0 + int(brng.integers(32, 72)))
                cy1 = min(S - 4, y1 - 14)
                _draw_branching_crack(bd, [(cx0, cy0), ((cx0 + cx1) // 2 + 8, (cy0 + cy1) // 2), (cx1, cy1)], width=3, seed=750 + ri * 10 + max(0, x0))

    base_path = os.path.join(OUT_DIR, "tex_sphinx_base_stone.png")
    base_img.save(base_path)

    # 3. tex_sphinx_crack.png: Đá khe nứt phong hóa màu nâu xám sậm thô ráp cho rãnh & vết sứt 3D
    cn1 = _noise_grid(S, S, 16, 781)
    cn2 = _noise_grid(S, S, 4, 782)
    carr = np.zeros((S, S, 3), dtype=np.float32)
    carr[..., 0] = 0.34 + (cn1 - 0.5) * 0.10 + (cn2 - 0.5) * 0.06
    carr[..., 1] = 0.25 + (cn1 - 0.5) * 0.08 + (cn2 - 0.5) * 0.05
    carr[..., 2] = 0.16 + (cn1 - 0.5) * 0.06 + (cn2 - 0.5) * 0.04
    crack_img = Image.fromarray(np.clip(carr * 255, 0, 255).astype(np.uint8), mode="RGB")
    cd = ImageDraw.Draw(crack_img, "RGBA")
    crng = np.random.default_rng(788)
    for _ in range(280):
        px = int(crng.integers(0, S))
        py = int(crng.integers(0, S))
        r = int(crng.integers(2, 6))
        cd.ellipse([px - r, py - r, px + r, py + r], fill=(42, 28, 16, 120))
    crack_path = os.path.join(OUT_DIR, "tex_sphinx_crack.png")
    crack_img.save(crack_path)

    return lime_path, base_path, crack_path


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_sphinx_limestone.png"),
        os.path.join(OUT_DIR, "tex_sphinx_base_stone.png"),
        os.path.join(OUT_DIR, "tex_sphinx_crack.png"),
    )


def make_tex_mat(name, img_path, roughness=0.90, tint=(0.82, 0.67, 0.45, 1.0)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path)
    tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.18
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def _spatial_hash_offset(x, y, z, amp_xy, amp_z, seed):
    """Hàm băm tất định theo tọa độ không gian -> mọi đỉnh trùng vị trí luôn dịch chuyển y hệt nhau (không hở mặt)."""
    key = f"{seed}:{round(x, 3):.3f},{round(y, 3):.3f},{round(z, 3):.3f}".encode("utf-8")
    digest = hashlib.blake2b(key, digest_size=8).digest()
    u0 = int.from_bytes(digest[0:2], "little") / 65535.0
    u1 = int.from_bytes(digest[2:4], "little") / 65535.0
    u2 = int.from_bytes(digest[4:6], "little") / 65535.0
    return (
        (u0 * 2.0 - 1.0) * amp_xy,
        (u1 * 2.0 - 1.0) * amp_xy,
        (u2 * 2.0 - 1.0) * amp_z,
    )


def _erode_vertices(verts, amp_xy=0.055, amp_z=0.035, seed=901, z_floor=0.05):
    """Làm gồ ghề nhẹ bất đối xứng trên tập đỉnh đá, giữ nguyên các đỉnh đáy <= z_floor."""
    seen = set()
    for v in verts:
        if not v.is_valid or v in seen:
            continue
        seen.add(v)
        if v.co.z <= z_floor:
            continue
        dx, dy, dz = _spatial_hash_offset(v.co.x, v.co.y, v.co.z, amp_xy, amp_z, seed)
        v.co.x += dx
        v.co.y += dy
        v.co.z = max(z_floor, v.co.z + dz)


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
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for v in vs for e in v.link_edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx
        return [v for v in bev.get("verts", []) if v.is_valid]
    return vs


def add_lofted_rings(bm, rings, mat_idx=0, cap_start=True, cap_end=True):
    """Nối chuỗi vòng mặt cắt khép kín cùng số đỉnh (hỗ trợ cả Y-sweep lẫn Z-sweep)."""
    if len(rings) < 2:
        return []
    ring_verts = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
    n = len(ring_verts[0])
    faces = []
    if cap_start and n >= 3:
        faces.append(bm.faces.new(list(reversed(ring_verts[0]))))
    for ri in range(len(ring_verts) - 1):
        a = ring_verts[ri]
        b = ring_verts[ri + 1]
        for i in range(n):
            ni = (i + 1) % n
            faces.append(bm.faces.new([a[i], a[ni], b[ni], b[i]]))
    if cap_end and n >= 3:
        faces.append(bm.faces.new(ring_verts[-1]))
    for f in faces:
        f.material_index = mat_idx
    return [v for r in ring_verts for v in r]


def make_yz_section(y, cx, z_bot, z_top, rx_bot, rx_mid, rx_top, z_mid_ratio=0.55):
    """Tạo vòng 8 đỉnh mặt cắt ngang (trên mặt phẳng XZ tại tọa độ Y) có đáy phẳng và lưng vát hữu cơ."""
    zm = z_bot + (z_top - z_bot) * z_mid_ratio
    z_shoulder = z_bot + (z_top - z_bot) * 0.84
    rx_sh = (rx_mid + rx_top) * 0.52
    return [
        (cx - rx_bot, y, z_bot),
        (cx + rx_bot, y, z_bot),
        (cx + rx_mid, y, zm),
        (cx + rx_sh, y, z_shoulder),
        (cx + rx_top, y, z_top),
        (cx - rx_top, y, z_top),
        (cx - rx_sh, y, z_shoulder),
        (cx - rx_mid, y, zm),
    ]


def make_oct_z_ring(cx, cy, z, rx, ry, bevel=0.35):
    """Tạo vòng 8 đỉnh trên mặt phẳng XY ở cao độ Z."""
    c1 = 1.0
    c2 = 1.0 - bevel
    pts = [
        (-c2, -c1), (c2, -c1), (c1, -c2), (c1, c2),
        (c2, c1), (-c2, c1), (-c1, c2), (-c1, -c2),
    ]
    return [(cx + px * rx, cy + py * ry, z) for px, py in pts]


def add_cylinder_seg(bm, p0, p1, r0, r1, segs=8, mat_idx=0):
    p0v = Vector(p0)
    p1v = Vector(p1)
    vec = p1v - p0v
    length = vec.length
    if length < 1e-5:
        return []
    ret = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r0, radius2=r1, depth=length
    )
    vs = ret["verts"]
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(vec.normalized())
    xf = Matrix.Translation((p0v + p1v) * 0.5) @ quat.to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=xf, verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx
    return vs


def add_tapered_prism(bm, p0, p1, sx0, sy0, sx1, sy1, mat_idx=0):
    p0v = Vector(p0)
    p1v = Vector(p1)
    dz = (p1v - p0v).length
    if dz < 1e-5:
        return []
    hx0, hy0 = sx0 * 0.5, sy0 * 0.5
    hx1, hy1 = sx1 * 0.5, sy1 * 0.5
    r0 = [(-hx0, -hy0, 0.0), (hx0, -hy0, 0.0), (hx0, hy0, 0.0), (-hx0, hy0, 0.0)]
    r1 = [(-hx1, -hy1, dz), (hx1, -hy1, dz), (hx1, hy1, dz), (-hx1, hy1, dz)]
    z_dir = (p1v - p0v).normalized()
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(z_dir)
    xf = Matrix.Translation(p0v) @ quat.to_matrix().to_4x4()
    v0 = [bm.verts.new(xf @ Vector(pt)) for pt in r0]
    v1 = [bm.verts.new(xf @ Vector(pt)) for pt in r1]
    faces = [
        bm.faces.new([v0[3], v0[2], v0[1], v0[0]]),
        bm.faces.new([v1[0], v1[1], v1[2], v1[3]]),
    ]
    for i in range(4):
        ni = (i + 1) % 4
        faces.append(bm.faces.new([v0[i], v0[ni], v1[ni], v1[i]]))
    for f in faces:
        f.material_index = mat_idx
    return v0 + v1


def add_3d_crack_seam(bm, pts, width=0.14, depth=0.18, mat_crack=2, mat_lip=0):
    """
    Dựng vết nứt 3D ngoằn ngoèo găm sâu vào bề mặt đá:
    lõi khe nứt màu tối (CRACK) kèm dải gờ đá vát cạnh gãy nhẹ hai bên (LIME) để rõ ở mọi góc nhìn.
    """
    for i in range(len(pts) - 1):
        p0 = Vector(pts[i])
        p1 = Vector(pts[i + 1])
        seg = p1 - p0
        slen = seg.length
        if slen < 1e-4:
            continue
        t_dir = seg.normalized()
        # Kéo dài nhẹ 2 đầu mỗi đoạn để gấp khúc nối liền mượt
        q0 = p0 - t_dir * 0.04
        q1 = p1 + t_dir * 0.04
        add_cylinder_seg(bm, q0, q1, width * 0.45, width * 0.42, segs=5, mat_idx=mat_crack)

        # Gờ đá vỡ hẹp song song khe nứt (hơi lệch lên & vào trong thân)
        up_ref = Vector((0.0, 0.0, 1.0)) if abs(t_dir.z) < 0.92 else Vector((0.0, 1.0, 0.0))
        side_dir = t_dir.cross(up_ref).normalized()
        for sgn in (-1.0, 1.0):
            off = side_dir * (sgn * width * 0.52) - Vector((0.0, 0.0, depth * 0.12))
            add_cylinder_seg(
                bm,
                p0 + off,
                p1 + off,
                width * 0.32,
                width * 0.28,
                segs=4,
                mat_idx=mat_lip,
            )


def apply_sphinx_uvs(bm):
    """Triplanar box UV theo tọa độ mét: trục V của mặt đứng gắn với Z để vân phân tầng nằm ngang tự nhiên."""
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        if f.material_index == 1:
            sc = 0.24
        elif f.material_index == 2:
            sc = 0.50
        else:
            sc = 0.14
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if az >= ax and az >= ay:
                lp[uv_layer].uv = (v.x * sc + 0.5, v.y * sc + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv_layer].uv = (v.y * sc + 0.5, v.z * sc)
            else:
                lp[uv_layer].uv = (v.x * sc + 0.5, v.z * sc)


def build_sphinx():
    lime_path, base_path, crack_path = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_lime = make_tex_mat("mat_sphinx_limestone", lime_path, roughness=0.90, tint=(0.80, 0.65, 0.43, 1.0))
    mat_base = make_tex_mat("mat_sphinx_base_stone", base_path, roughness=0.92, tint=(0.73, 0.58, 0.38, 1.0))
    mat_crack = make_tex_mat("mat_sphinx_crack", crack_path, roughness=0.95, tint=(0.34, 0.25, 0.16, 1.0))
    LIME, BASE, CRACK = 0, 1, 2

    bm = bmesh.new()

    # =========================================================================
    # 1. BỆ ĐÁ 2 BẬC & MẢNG ĐÁ GIA CỐ CỔ ĐẠI BẤT ĐỐI XỨNG (z = 0.00..1.45m)
    # =========================================================================
    b1_vs = add_box(bm, (0.0, 0.0, 0.20), (6.00, 16.00, 0.40), mat_idx=BASE, bevel=0.06)
    _erode_vertices(b1_vs, amp_xy=0.018, amp_z=0.015, seed=101, z_floor=0.05)

    b2_vs = add_box(bm, (0.0, 0.0, 0.53), (5.52, 15.40, 0.26), mat_idx=BASE, bevel=0.05)
    _erode_vertices(b2_vs, amp_xy=0.030, amp_z=0.025, seed=102, z_floor=0.41)

    # Khối đá gia cố mạn trái & phải tách thành nhiều tảng cao thấp bất đều kèm khe vữa tối
    block_clusters = [
        # (center_x, center_y, center_z, sx, sy, sz, rot_z, mat)
        (-2.22, -4.35, 0.92, 0.66, 2.35, 0.56,  0.01, BASE),
        (-2.24, -1.90, 0.88, 0.64, 2.20, 0.48, -0.02, BASE),
        (-2.20,  0.40, 0.96, 0.68, 2.15, 0.64,  0.02, BASE),
        (-2.08, -3.10, 1.30, 0.46, 3.10, 0.34,  0.01, BASE),
        (-2.12, -0.15, 1.38, 0.48, 2.35, 0.38, -0.01, BASE),
        ( 2.24, -4.15, 0.94, 0.66, 2.65, 0.60, -0.02, BASE),
        ( 2.22, -1.55, 0.86, 0.64, 2.10, 0.44,  0.02, BASE),
        ( 2.24,  0.65, 0.92, 0.66, 1.95, 0.56, -0.01, BASE),
        ( 2.10, -2.65, 1.32, 0.46, 3.55, 0.36, -0.01, BASE),
        ( 2.08,  0.20, 1.28, 0.44, 1.85, 0.30,  0.02, BASE),
        # Khe nứt tối giữa các mảng đá gia cố
        (-2.24, -3.10, 0.90, 0.56, 0.14, 0.50,  0.00, CRACK),
        (-2.22, -0.75, 0.92, 0.58, 0.14, 0.54,  0.00, CRACK),
        ( 2.24, -2.70, 0.90, 0.58, 0.14, 0.50,  0.00, CRACK),
        ( 2.24, -0.40, 0.88, 0.56, 0.14, 0.48,  0.00, CRACK),
    ]
    for bi, (bx, by, bz, sx, sy, sz, rz, bmat) in enumerate(block_clusters):
        bvs = add_box(bm, (bx, by, bz), (sx, sy, sz), mat_idx=bmat, rot_euler=(0.0, 0.0, rz), bevel=0.04)
        _erode_vertices(bvs, amp_xy=0.032, amp_z=0.022, seed=120 + bi, z_floor=0.65)

    # Cục đá sứt nhỏ nằm sát góc bệ (đáy z=0.0, lùi gọn trong 6x16m để giữ nguyên kích thước tổng)
    chip1 = add_box(bm, (-2.68, 6.20, 0.22), (0.48, 0.72, 0.44), mat_idx=BASE, rot_euler=(0.0, 0.0, 0.18), bevel=0.05)
    _erode_vertices(chip1, amp_xy=0.04, amp_z=0.03, seed=181, z_floor=0.02)
    chip2 = add_box(bm, (2.66, -6.10, 0.20), (0.50, 0.68, 0.40), mat_idx=BASE, rot_euler=(0.0, 0.0, -0.22), bevel=0.05)
    _erode_vertices(chip2, amp_xy=0.04, amp_z=0.03, seed=182, z_floor=0.02)

    # Vết mẻ sậm màu dạng khe nứt đứng ở cạnh bệ đá tầng 1 & 2 (tự nhiên, không lồi thanh ngang)
    for cx_m, cy_m, sx_m, sy_m, sz_m, cz_m in (
        (-2.70,  2.35, 0.16, 0.28, 0.26, 0.53),
        ( 2.70, -2.85, 0.16, 0.30, 0.26, 0.53),
        ( 0.85,  7.66, 0.14, 0.16, 0.26, 0.53),
        (-1.25,  7.96, 0.14, 0.16, 0.38, 0.20),
    ):
        mvs = add_box(bm, (cx_m, cy_m, cz_m), (sx_m, sy_m, sz_m), mat_idx=CRACK, bevel=0.02)
        _erode_vertices(mvs, amp_xy=0.02, amp_z=0.015, seed=191, z_floor=0.02)

    # =========================================================================
    # 2. THÂN SƯ TỬ NẰM PHỤC & CÁC TẦNG ĐÁ PHONG HÓA DỌC SƯỜN (z = 0.65..4.15m)
    # =========================================================================
    body_specs = [
        # (y,      z_bot, z_top, rx_bot, rx_mid, rx_top, z_mid_ratio)
        (-7.30,   0.64,  1.65,  1.15,   1.25,   0.70,   0.52),
        (-6.50,   0.64,  3.10,  1.88,   2.18,   1.22,   0.50),
        (-5.10,   0.64,  3.82,  2.10,   2.32,   1.42,   0.54),
        (-3.20,   0.64,  3.62,  1.96,   2.12,   1.30,   0.55),
        (-1.10,   0.64,  3.68,  1.92,   2.08,   1.30,   0.55),
        ( 0.85,   0.64,  4.05,  2.05,   2.25,   1.44,   0.56),
        ( 2.25,   0.64,  4.08,  1.98,   2.18,   1.40,   0.56),
        ( 3.25,   0.64,  3.48,  1.58,   1.68,   1.02,   0.54),
        ( 3.65,   0.64,  2.55,  1.12,   1.16,   0.70,   0.50),
    ]
    body_rings = [make_yz_section(y, 0.0, zb, zt, rxb, rxm, rxt, zmr) for (y, zb, zt, rxb, rxm, rxt, zmr) in body_specs]
    body_vs = add_lofted_rings(bm, body_rings, mat_idx=LIME, cap_start=True, cap_end=True)
    _erode_vertices(body_vs, amp_xy=0.068, amp_z=0.048, seed=210, z_floor=0.66)

    # Tầng đá bị gió cát bào mòn dọc 2 sườn thân (gờ đá LIME xen khe tối CRACK bất đều)
    strata_ledges = [
        (-1.98, -3.55, 2.02, 0.34, 2.60, 0.38, LIME),
        (-2.00, -0.75, 2.08, 0.32, 2.35, 0.34, LIME),
        (-1.96, -2.15, 2.06, 0.28, 0.45, 0.28, CRACK),
        (-1.78, -2.50, 2.86, 0.30, 3.80, 0.24, LIME),
        (-1.74, -2.40, 2.74, 0.24, 3.60, 0.12, CRACK),
        ( 1.98, -3.20, 2.04, 0.34, 2.85, 0.38, LIME),
        ( 1.98, -0.35, 2.06, 0.32, 2.25, 0.34, LIME),
        ( 1.96, -1.75, 2.05, 0.28, 0.42, 0.26, CRACK),
        ( 1.78, -2.20, 2.88, 0.30, 3.70, 0.24, LIME),
        ( 1.74, -2.15, 2.76, 0.24, 3.45, 0.12, CRACK),
    ]
    for si, (lx, ly, lz, sx, sy, sz, smat) in enumerate(strata_ledges):
        lvs = add_box(bm, (lx, ly, lz), (sx, sy, sz), mat_idx=smat, bevel=0.04)
        _erode_vertices(lvs, amp_xy=0.042, amp_z=0.032, seed=240 + si, z_floor=0.70)

    # =========================================================================
    # 3. HAI CHÂN SAU GẬP SÁT HÔNG & ĐUÔI QUẤN HÔNG PHẢI
    # =========================================================================
    for idx_s, sx in enumerate((-1.0, 1.0)):
        thigh_rings = [
            make_yz_section(-6.60, sx * 2.05, 0.64, 2.05, 0.48, 0.56, 0.30, 0.55),
            make_yz_section(-5.40, sx * 2.24, 0.64, 2.68, 0.58, 0.68, 0.38, 0.55),
            make_yz_section(-4.00, sx * 2.28, 0.64, 2.52, 0.56, 0.64, 0.36, 0.55),
            make_yz_section(-2.50, sx * 2.18, 0.64, 1.85, 0.50, 0.54, 0.32, 0.50),
            make_yz_section(-1.35, sx * 2.12, 0.64, 1.38, 0.44, 0.46, 0.28, 0.50),
        ]
        tvs = add_lofted_rings(bm, thigh_rings, mat_idx=LIME, cap_start=True, cap_end=True)
        _erode_vertices(tvs, amp_xy=0.055, amp_z=0.040, seed=310 + idx_s, z_floor=0.66)

        rpaw = add_box(bm, (sx * 2.06, -1.15, 0.88), (0.78, 1.05, 0.48), mat_idx=LIME, bevel=0.07)
        _erode_vertices(rpaw, amp_xy=0.038, amp_z=0.028, seed=320 + idx_s, z_floor=0.66)

    tail_pts = [
        ( 0.00, -6.45, 1.85, 0.34),
        ( 0.85, -6.88, 1.80, 0.30),
        ( 1.75, -6.82, 1.62, 0.27),
        ( 2.38, -6.25, 1.42, 0.25),
        ( 2.66, -5.05, 1.24, 0.24),
        ( 2.62, -3.70, 1.15, 0.22),
        ( 2.48, -2.95, 1.12, 0.28),
        ( 2.40, -2.55, 1.10, 0.14),
    ]
    for i in range(len(tail_pts) - 1):
        p0 = tail_pts[i][:3]
        p1 = tail_pts[i + 1][:3]
        r0, r1 = tail_pts[i][3], tail_pts[i + 1][3]
        tail_vs = add_cylinder_seg(bm, p0, p1, r0, r1, segs=8, mat_idx=LIME)
        _erode_vertices(tail_vs, amp_xy=0.025, amp_z=0.020, seed=340 + i, z_floor=0.70)

    # =========================================================================
    # 4. HAI CHÂN TRƯỚC DUỖI THẲNG & BÀN CHÂN 4 NGÓN + BIA DREAM STELE
    # =========================================================================
    for idx_s, sx in enumerate((-1.0, 1.0)):
        shoulder_rings = [
            make_yz_section(1.30, sx * 1.65, 0.64, 3.05, 0.66, 0.72, 0.42, 0.52),
            make_yz_section(2.35, sx * 1.72, 0.64, 2.85, 0.68, 0.74, 0.44, 0.52),
            make_yz_section(3.30, sx * 1.72, 0.64, 2.15, 0.62, 0.68, 0.42, 0.50),
            make_yz_section(4.30, sx * 1.68, 0.64, 1.72, 0.56, 0.60, 0.38, 0.50),
            make_yz_section(5.85, sx * 1.66, 0.64, 1.56, 0.54, 0.58, 0.36, 0.50),
            make_yz_section(6.55, sx * 1.66, 0.64, 1.48, 0.56, 0.58, 0.36, 0.50),
        ]
        sh_vs = add_lofted_rings(bm, shoulder_rings, mat_idx=LIME, cap_start=True, cap_end=True)
        _erode_vertices(sh_vs, amp_xy=0.048, amp_z=0.036, seed=410 + idx_s, z_floor=0.66)

        fpaw = add_box(bm, (sx * 1.66, 6.72, 1.00), (1.28, 0.92, 0.72), mat_idx=LIME, bevel=0.08)
        _erode_vertices(fpaw, amp_xy=0.036, amp_z=0.028, seed=420 + idx_s, z_floor=0.66)
        for toe_i, dx_toe in enumerate((-0.44, -0.15, 0.15, 0.44)):
            toe_len = 0.88 if toe_i in (1, 2) else 0.76
            tv = add_tapered_prism(
                bm,
                (sx * 1.66 + dx_toe, 7.00, 0.94),
                (sx * 1.66 + dx_toe, 7.00 + toe_len, 0.84),
                0.26, 0.54, 0.19, 0.36,
                mat_idx=LIME,
            )
            _erode_vertices(tv, amp_xy=0.018, amp_z=0.014, seed=430 + idx_s * 10 + toe_i, z_floor=0.66)

    # Bia đá Dream Stele cổ trước ngực (sứt góc nhẹ)
    st_base = add_box(bm, (0.0, 3.92, 0.82), (1.36, 0.52, 0.36), mat_idx=BASE, bevel=0.04)
    _erode_vertices(st_base, amp_xy=0.025, amp_z=0.018, seed=451, z_floor=0.66)
    st_body = add_box(bm, (0.0, 3.88, 1.48), (1.06, 0.34, 1.05), mat_idx=LIME, bevel=0.06)
    _erode_vertices(st_body, amp_xy=0.022, amp_z=0.018, seed=452, z_floor=0.68)
    st_top = add_tapered_prism(bm, (0.0, 3.88, 1.98), (0.0, 3.88, 2.22), 1.02, 0.32, 0.66, 0.24, mat_idx=LIME)
    _erode_vertices(st_top, amp_xy=0.022, amp_z=0.018, seed=453, z_floor=0.68)

    # =========================================================================
    # 5. CÁC VẾT NỨT 3D NGOẰN NGOÈO SÂU TRÊN THÂN, VAI, NGỰC, BÀN CHÂN & BIA
    # =========================================================================
    # Vết nứt 1: Nứt lớn chạy từ giữa lưng xuống sườn trái (-X)
    add_3d_crack_seam(bm, [
        (-0.25, -2.10, 3.60),
        (-1.15, -2.38, 3.45),
        (-1.68, -2.72, 2.96),
        (-1.88, -2.54, 2.42),
        (-2.05, -2.86, 1.88),
        (-1.98, -2.72, 1.48),
    ], width=0.16, depth=0.18, mat_crack=CRACK, mat_lip=LIME)

    # Vết nứt 2: Nứt lớn chạy chéo qua hông phải & vai phải (+X)
    add_3d_crack_seam(bm, [
        (0.45,  0.65, 3.98),
        (1.25,  0.92, 3.82),
        (1.78,  1.28, 3.30),
        (1.94,  1.12, 2.75),
        (2.08,  1.42, 2.15),
        (2.04,  1.32, 1.56),
    ], width=0.16, depth=0.18, mat_crack=CRACK, mat_lip=LIME)

    # Vết nứt 3: Nứt ngang mạn sườn sau bên phải (+X)
    add_3d_crack_seam(bm, [
        (1.22, -4.65, 3.66),
        (1.85, -4.42, 3.22),
        (2.06, -4.78, 2.68),
        (2.18, -4.55, 2.10),
    ], width=0.14, depth=0.16, mat_crack=CRACK, mat_lip=LIME)

    # Vết nứt 4: Nứt chéo mặt trước ức ngực & vai trái
    add_3d_crack_seam(bm, [
        (-0.95, 3.05, 3.45),
        (-0.42, 3.32, 3.12),
        (-0.62, 3.55, 2.66),
        (-0.28, 3.62, 2.25),
    ], width=0.13, depth=0.14, mat_crack=CRACK, mat_lip=LIME)

    # Vết nứt 5: Trên mu bàn chân trước trái (+X) & bia Dream Stele
    add_3d_crack_seam(bm, [
        (1.24, 6.32, 1.34),
        (1.56, 6.58, 1.36),
        (1.92, 6.45, 1.32),
        (2.18, 6.72, 1.24),
    ], width=0.10, depth=0.12, mat_crack=CRACK, mat_lip=LIME)

    add_3d_crack_seam(bm, [
        (-0.48, 4.03, 1.82),
        (-0.18, 4.04, 1.56),
        (-0.32, 4.04, 1.22),
    ], width=0.07, depth=0.09, mat_crack=CRACK, mat_lip=LIME)

    # Vết nứt 6: Khía nứt gãy hõm vào mép lưng - bả vai (nằm chìm sát mặt lưng, không lồi lên)
    add_box(bm, (-0.82, -4.45, 3.62), (0.95, 0.14, 0.10), mat_idx=CRACK, rot_euler=(0.0, 0.06, 0.42), bevel=0.02)
    add_box(bm, ( 0.42, -1.95, 3.56), (0.85, 0.12, 0.08), mat_idx=CRACK, rot_euler=(0.0, -0.04, -0.35), bevel=0.02)

    # =========================================================================
    # 6. CỔ, ĐẦU PHARAOH, MŨ NEMES SỨT MẺ & KHUÔN MẶT PHONG HÓA (z = 3.5..7.0m)
    # =========================================================================
    neck_rings = [
        make_oct_z_ring(0.0, 2.15, 3.45, 1.38, 1.45, bevel=0.34),
        make_oct_z_ring(0.0, 2.25, 4.15, 1.22, 1.28, bevel=0.34),
        make_oct_z_ring(0.0, 2.38, 4.78, 1.10, 1.15, bevel=0.34),
    ]
    neck_vs = add_lofted_rings(bm, neck_rings, mat_idx=LIME)
    _erode_vertices(neck_vs, amp_xy=0.032, amp_z=0.022, seed=501, z_floor=3.40)

    crown_rings = [
        make_oct_z_ring(0.0, 2.35, 4.68, 1.24, 1.28, bevel=0.35),
        make_oct_z_ring(0.0, 2.40, 5.45, 1.36, 1.42, bevel=0.36),
        make_oct_z_ring(0.0, 2.36, 6.20, 1.34, 1.40, bevel=0.36),
        make_oct_z_ring(0.0, 2.24, 6.68, 1.15, 1.24, bevel=0.38),
        make_oct_z_ring(0.0, 2.12, 7.00, 0.72, 0.84, bevel=0.40),
    ]
    crown_vs = add_lofted_rings(bm, crown_rings, mat_idx=LIME)
    _erode_vertices(crown_vs, amp_xy=0.035, amp_z=0.024, seed=502, z_floor=4.60)

    # Dải băng trán mũ Nemes + khe nứt mảnh bên phải (-X)
    hb_vs = add_box(bm, (0.0, 2.52, 6.18), (2.68, 2.56, 0.22), mat_idx=LIME, bevel=0.04)
    _erode_vertices(hb_vs, amp_xy=0.022, amp_z=0.015, seed=503, z_floor=5.90)
    add_3d_crack_seam(bm, [(-0.76, 3.74, 6.32), (-0.88, 3.74, 6.08)], width=0.06, depth=0.08, mat_crack=CRACK, mat_lip=LIME)

    # Hai cánh mũ Nemes (bên trái +X sứt hụt rìa dưới tự nhiên; bên phải -X có vết nứt chéo)
    for sx in (-1.0, 1.0):
        bottom_cut = 0.26 if sx > 0.0 else 0.0
        wing_rings = [
            [(sx * 0.45, 1.65, 6.32), (sx * 1.48, 1.85, 6.32), (sx * 1.56, 2.95, 6.20), (sx * 0.45, 3.05, 6.20)],
            [(sx * 0.45, 1.42, 5.55), (sx * 2.14, 1.68, 5.55), (sx * 2.20, 2.80, 5.52), (sx * 0.45, 2.96, 5.52)],
            [(sx * 0.45, 1.38, 4.82), (sx * (2.06 - bottom_cut * 0.4), 1.72, 4.82), (sx * (2.10 - bottom_cut * 0.4), 2.68, 4.82), (sx * 0.45, 2.90, 4.82)],
            [(sx * 0.45, 1.55, 4.22 + bottom_cut), (sx * (1.72 - bottom_cut * 0.6), 1.88, 4.22 + bottom_cut), (sx * (1.76 - bottom_cut * 0.6), 2.54, 4.22 + bottom_cut), (sx * 0.45, 2.82, 4.22 + bottom_cut)],
        ]
        wvs = add_lofted_rings(bm, wing_rings, mat_idx=LIME)
        _erode_vertices(wvs, amp_xy=0.030, amp_z=0.025, seed=510 + (1 if sx > 0 else 2), z_floor=4.15)

        for rib_z, rib_x, rib_w in ((5.82, 1.45, 0.85), (5.38, 1.60, 1.08), (4.96, 1.56, 1.02), (4.56, 1.42, 0.82)):
            if sx > 0.0 and rib_z < 4.70:
                continue
            add_box(bm, (sx * rib_x, 2.74, rib_z), (rib_w, 0.24, 0.12), mat_idx=LIME, bevel=0.02)

        add_tapered_prism(
            bm,
            (sx * 1.12, 2.58, 4.45),
            (sx * 1.06, 2.96, 3.22),
            0.54, 0.44, 0.42, 0.34,
            mat_idx=LIME,
        )

    # Vết nứt 3D chạy chéo trên cánh mũ Nemes bên phải (-X) và bên trái (+X) ôm sát bề mặt
    add_3d_crack_seam(bm, [
        (-1.42, 2.86, 5.95),
        (-1.68, 2.80, 5.54),
        (-1.58, 2.74, 5.10),
        (-1.74, 2.66, 4.66),
    ], width=0.07, depth=0.09, mat_crack=CRACK, mat_lip=LIME)
    add_3d_crack_seam(bm, [
        ( 1.32, 2.82, 5.42),
        ( 1.56, 2.74, 4.98),
        ( 1.42, 2.68, 4.60),
    ], width=0.07, depth=0.09, mat_crack=CRACK, mat_lip=LIME)

    # Đuôi khăn Nemes rủ xuống sau gáy + vết nứt ngang cổ
    add_tapered_prism(bm, (0.0, 1.32, 5.05), (0.0, 0.78, 3.45), 1.42, 0.68, 0.92, 0.48, mat_idx=LIME)
    add_3d_crack_seam(bm, [
        (-0.82, 2.98, 4.58),
        (-0.15, 3.25, 4.42),
        ( 0.62, 3.12, 4.48),
    ], width=0.08, depth=0.10, mat_crack=CRACK, mat_lip=LIME)

    # Rắn hổ mang Uraeus điêu khắc đá trên trán (hơi mòn đầu rắn)
    add_box(bm, (0.0, 3.74, 6.26), (0.26, 0.24, 0.32), mat_idx=LIME, bevel=0.03)
    add_tapered_prism(bm, (0.0, 3.80, 6.38), (0.0, 3.90, 6.66), 0.34, 0.20, 0.16, 0.20, mat_idx=LIME)

    # Khuôn mặt Pharaoh hướng thẳng +Y (giữ uy nghi, mũi sứt mòn nhẹ cùng chất đá LIME)
    face_rings = [
        make_oct_z_ring(0.0, 3.14, 4.62, 0.56, 0.46, bevel=0.38),
        make_oct_z_ring(0.0, 3.22, 4.98, 0.80, 0.56, bevel=0.38),
        make_oct_z_ring(0.0, 3.28, 5.44, 0.92, 0.62, bevel=0.38),
        make_oct_z_ring(0.0, 3.26, 5.88, 0.92, 0.62, bevel=0.38),
        make_oct_z_ring(0.0, 3.16, 6.18, 0.86, 0.56, bevel=0.38),
    ]
    add_lofted_rings(bm, face_rings, mat_idx=LIME)

    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 1.06, 3.06, 5.44), (0.20, 0.32, 0.58), mat_idx=LIME, bevel=0.04)

    for sx in (-1.0, 1.0):
        add_tapered_prism(
            bm,
            (sx * 0.12, 3.80, 5.86),
            (sx * 0.72, 3.72, 5.80),
            0.18, 0.24, 0.14, 0.18,
            mat_idx=LIME,
        )
        add_tapered_prism(
            bm,
            (sx * 0.44, 3.78, 5.56),
            (sx * 0.48, 3.68, 5.20),
            0.44, 0.22, 0.38, 0.18,
            mat_idx=LIME,
        )
        add_box(bm, (sx * 0.42, 3.85, 5.65), (0.34, 0.14, 0.11), mat_idx=LIME, bevel=0.025)

    # Sống mũi Pharaoh cụt mòn gồ ghề nhẹ cùng màu đá vôi (tự nhiên kiểu Đại Nhân Sư Giza)
    add_tapered_prism(bm, (0.0, 3.84, 5.84), (0.0, 3.90, 5.40), 0.18, 0.20, 0.28, 0.18, mat_idx=LIME)
    add_box(bm, (0.0, 3.86, 5.36), (0.30, 0.14, 0.10), mat_idx=LIME, rot_euler=(0.22, 0.0, 0.08), bevel=0.02)

    # Vết nứt mảnh trên má trái (+X) tăng nét cổ đại
    add_3d_crack_seam(bm, [
        (0.56, 3.82, 5.58),
        (0.68, 3.76, 5.28),
        (0.52, 3.72, 5.02),
    ], width=0.045, depth=0.06, mat_crack=CRACK, mat_lip=LIME)

    add_tapered_prism(bm, (0.0, 3.84, 5.10), (0.0, 3.82, 4.94), 0.54, 0.22, 0.48, 0.20, mat_idx=LIME)
    add_tapered_prism(bm, (0.0, 3.74, 4.90), (0.0, 3.62, 4.64), 0.48, 0.26, 0.34, 0.24, mat_idx=LIME)

    # Hoàn thiện pháp tuyến, UV và đặt đáy chính xác ở Z = 0.0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_sphinx_uvs(bm)

    mesh = bpy.data.meshes.new("PyramidSphinx_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    mesh.materials.append(mat_lime)
    mesh.materials.append(mat_base)
    mesh.materials.append(mat_crack)

    obj = bpy.data.objects.new("PyramidSphinx", mesh)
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

    blend_path = os.path.join(OUT_DIR, "pyramid_sphinx.blend")
    glb_path = os.path.join(OUT_DIR, "pyramid_sphinx.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
    )
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print(f"DONE pyramid_sphinx ({len(obj.data.polygons)} polys, {tris} tris) -> {glb_path}")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build_sphinx()
