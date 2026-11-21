"""
Tạo asset 3D: Tượng Thần Anubis Gác Mộ Pharaoh (Pyramid Statue)
Thư mục nguồn: assets/models/desert/pyramid_statue/
Đầu ra:
  - tex_statue_sandstone.png (512x512 hand-painted carved temple sandstone)
  - tex_statue_obsidian.png  (512x512 hand-painted polished dark obsidian basalt)
  - tex_statue_nemes.png     (512x512 royal gold & turquoise striped Nemes cloth)
  - pyramid_statue.blend, pyramid_statue.glb
Quy ước: min_z = 0, mặt trước hướng -Y (sang GLB Y-up thành +Z), cao ~3.56m, đế ~1.40m x 1.54m.
"""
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
    pil_l = Image.fromarray((grid * 255).astype(np.uint8), mode="L")
    resized = pil_l.resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(resized, dtype=np.float32) / 255.0


def generate_textures():
    S = 512
    # 1. tex_statue_sandstone.png: đá sa thạch chạm khắc ấm hài hòa với hầm mộ & chậu lửa
    n1 = _noise_grid(S, S, 28, 401)
    n2 = _noise_grid(S, S, 7, 402)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = 0.80 + (n1 - 0.5) * 0.14 + (n2 - 0.5) * 0.06
    arr[..., 1] = 0.62 + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.05
    arr[..., 2] = 0.39 + (n1 - 0.5) * 0.08 + (n2 - 0.5) * 0.03
    stone_img = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(stone_img, "RGBA")
    for row_i, y in enumerate((96, 208, 320, 432)):
        sd.line([(0, y), (S, y)], fill=(86, 54, 26, 175), width=4)
        sd.line([(0, y + 4), (S, y + 4)], fill=(246, 212, 152, 115), width=2)
        offset = 64 if row_i % 2 == 1 else 0
        next_y = (y + 112) if y < 432 else S
        for x in range(offset, S, 128):
            sd.line([(x, y), (x, next_y)], fill=(92, 58, 28, 120), width=3)
    # Đường chạm viền hoa văn Ai Cập mảnh
    for x in range(20, S, 44):
        sd.rectangle([x, 120, x + 20, 186], outline=(112, 72, 34, 90), width=2)
    stone_img = stone_img.filter(ImageFilter.SMOOTH_MORE)
    stone_p = os.path.join(OUT_DIR, "tex_statue_sandstone.png")
    stone_img.save(stone_p)

    # 2. tex_statue_obsidian.png: đá huyền võ/obsidian bóng nhẹ có vân khoáng, không bị bệt đen
    on1 = _noise_grid(S, S, 20, 405)
    on2 = _noise_grid(S, S, 5, 406)
    oarr = np.zeros((S, S, 3), dtype=np.float32)
    oarr[..., 0] = 0.15 + (on1 - 0.5) * 0.07 + (on2 - 0.5) * 0.04
    oarr[..., 1] = 0.15 + (on1 - 0.5) * 0.07 + (on2 - 0.5) * 0.04
    oarr[..., 2] = 0.21 + (on1 - 0.5) * 0.09 + (on2 - 0.5) * 0.05
    obs_img = Image.fromarray(np.clip(oarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    od = ImageDraw.Draw(obs_img, "RGBA")
    rng = np.random.default_rng(409)
    for _ in range(180):
        px = int(rng.integers(0, S))
        py = int(rng.integers(0, S))
        pr = int(rng.integers(1, 3))
        od.ellipse([px - pr, py - pr, px + pr, py + pr], fill=(92, 108, 138, 70))
    obs_img = obs_img.filter(ImageFilter.SMOOTH)
    obs_p = os.path.join(OUT_DIR, "tex_statue_obsidian.png")
    obs_img.save(obs_p)

    # 3. tex_statue_nemes.png: sọc vàng hoàng gia & ngọc lam Ai Cập cho mũ Nemes và khố Shendyt
    nn = _noise_grid(S, S, 16, 412)
    n_img = Image.new("RGB", (S, S), (22, 114, 124))
    nd = ImageDraw.Draw(n_img, "RGBA")
    stripes = 8  # 4 cặp sọc vàng/ngọc theo chiều dọc V -> khớp mật độ đẹp trên mũ & khố
    sh = S // stripes
    for si in range(stripes):
        y0 = si * sh
        y1 = y0 + sh
        is_gold = (si % 2 == 0)
        base_col = (234, 184, 58, 255) if is_gold else (22, 112, 124, 255)
        hi_col = (252, 214, 110, 150) if is_gold else (46, 156, 166, 135)
        nd.rectangle([0, y0, S, y1], fill=base_col)
        nd.rectangle([0, y0 + 5, S, y0 + 13], fill=hi_col)
        nd.line([(0, y0), (S, y0)], fill=(38, 28, 18, 210), width=4)
        nd.line([(0, y1 - 2), (S, y1 - 2)], fill=(38, 28, 18, 195), width=3)
    narr = np.asarray(n_img, dtype=np.float32) / 255.0
    narr = np.clip(narr + (nn[..., None] - 0.5) * 0.06, 0.0, 1.0)
    nemes_p = os.path.join(OUT_DIR, "tex_statue_nemes.png")
    Image.fromarray((narr * 255).astype(np.uint8), mode="RGB").save(nemes_p)
    return stone_p, obs_p, nemes_p


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_statue_sandstone.png"),
        os.path.join(OUT_DIR, "tex_statue_obsidian.png"),
        os.path.join(OUT_DIR, "tex_statue_nemes.png"),
    )


def make_tex_mat(name, img_path, roughness=0.85, metallic=0.0, tint=(1, 1, 1, 1)):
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
        bsdf.inputs["Specular IOR Level"].default_value = 0.30
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def make_solid_mat(name, rgba, roughness=0.35, metallic=0.0, emit_col=None, emit_energy=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.35
    if emit_energy > 0.0 and "Emission Color" in bsdf.inputs:
        ecol = emit_col if emit_col is not None else rgba
        bsdf.inputs["Emission Color"].default_value = ecol
        bsdf.inputs["Emission Strength"].default_value = emit_energy
    mat.diffuse_color = rgba
    return mat


def add_box(bm, center, size_xyz, mat_idx=0, rot_euler=(0.0, 0.0, 0.0)):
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
    return vs


def add_tapered_prism(bm, p0, p1, sx0, sy0, sx1, sy1, mat_idx=0):
    """Khối hộp vát 4 mặt nối 2 mặt cắt theo trục Z hoặc đoạn thẳng bất kỳ."""
    p0v = Vector(p0)
    p1v = Vector(p1)
    dz = (p1v - p0v).length
    if dz < 1e-5:
        return []
    hx0, hy0 = sx0 * 0.5, sy0 * 0.5
    hx1, hy1 = sx1 * 0.5, sy1 * 0.5
    r0 = [
        Vector((-hx0, -hy0, 0.0)),
        Vector((hx0, -hy0, 0.0)),
        Vector((hx0, hy0, 0.0)),
        Vector((-hx0, hy0, 0.0)),
    ]
    r1 = [
        Vector((-hx1, -hy1, dz)),
        Vector((hx1, -hy1, dz)),
        Vector((hx1, hy1, dz)),
        Vector((-hx1, hy1, dz)),
    ]
    z_dir = (p1v - p0v).normalized()
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(z_dir)
    xf = Matrix.Translation(p0v) @ quat.to_matrix().to_4x4()
    v0 = [bm.verts.new(xf @ pt) for pt in r0]
    v1 = [bm.verts.new(xf @ pt) for pt in r1]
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


def add_lofted_rings(bm, rings, mat_idx=0, cap_bot=True, cap_top=True):
    """Nối chuỗi các vòng đỉnh khép kín (cùng số đỉnh) tạo khối điêu khắc đa giác sắc nét."""
    if len(rings) < 2:
        return []
    ring_verts = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
    n = len(ring_verts[0])
    faces = []
    if cap_bot and n >= 3:
        faces.append(bm.faces.new(list(reversed(ring_verts[0]))))
    for ri in range(len(ring_verts) - 1):
        a = ring_verts[ri]
        b = ring_verts[ri + 1]
        for i in range(n):
            ni = (i + 1) % n
            faces.append(bm.faces.new([a[i], a[ni], b[ni], b[i]]))
    if cap_top and n >= 3:
        faces.append(bm.faces.new(ring_verts[-1]))
    for f in faces:
        f.material_index = mat_idx
    return [v for r in ring_verts for v in r]


def make_oct_ring(cx, cy, z, rx, ry, bevel=0.38):
    """Tạo vòng 8 cạnh vát góc đều quanh (cx, cy, z) phục vụ loft chi tiết hữu cơ."""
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


def add_faceted_gem(bm, center, scale_xyz, mat_idx=5, rot_z=0.0):
    ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
    vs = ret["verts"]
    xf = (
        Matrix.Translation(center)
        @ Matrix.Rotation(rot_z, 4, "Z")
        @ Matrix.Diagonal((scale_xyz[0], scale_xyz[1], scale_xyz[2], 1.0))
    )
    bmesh.ops.transform(bm, matrix=xf, verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx
    return vs


def apply_uvs(bm):
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        is_nemes = (f.material_index == 4)
        for lp in f.loops:
            v = lp.vert.co
            if is_nemes:
                # Sọc ngang sắc nét chạy theo chiều Z trên mũ Nemes và khố Shendyt
                lp[uv].uv = ((v.x + v.y) * 0.65 + 0.5, v.z * 1.35)
            elif az >= ax and az >= ay:
                lp[uv].uv = (v.x * 0.45 + 0.5, v.y * 0.45 + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * 0.45 + 0.5, v.z * 0.45 + 0.5)
            else:
                lp[uv].uv = (v.x * 0.45 + 0.5, v.z * 0.45 + 0.5)


def build_statue():
    stone_p, obs_p, nemes_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    # 7 slot vật liệu rõ ràng theo tên để tái ánh xạ chuẩn sang Godot
    m_sandstone = make_tex_mat("mat_statue_sandstone", stone_p, roughness=0.86, tint=(0.82, 0.65, 0.42, 1.0))
    m_stone_dk = make_tex_mat("mat_statue_stone_dark", stone_p, roughness=0.90, tint=(0.40, 0.30, 0.22, 1.0))
    m_obsidian = make_tex_mat("mat_statue_obsidian", obs_p, roughness=0.38, metallic=0.18, tint=(0.17, 0.17, 0.23, 1.0))
    m_gold = make_solid_mat("mat_statue_gold", (0.95, 0.74, 0.22, 1.0), roughness=0.26, metallic=0.82, emit_col=(0.95, 0.72, 0.18, 1.0), emit_energy=0.08)
    m_nemes = make_tex_mat("mat_statue_nemes", nemes_p, roughness=0.50, metallic=0.22, tint=(0.85, 0.74, 0.36, 1.0))
    m_gem = make_solid_mat("mat_statue_gem", (0.18, 0.88, 0.82, 1.0), roughness=0.18, metallic=0.10, emit_col=(0.20, 0.92, 0.86, 1.0), emit_energy=1.8)
    m_eye = make_solid_mat("mat_statue_eye", (1.0, 0.84, 0.20, 1.0), roughness=0.15, metallic=0.05, emit_col=(1.0, 0.84, 0.20, 1.0), emit_energy=2.4)

    mats = [m_sandstone, m_stone_dk, m_obsidian, m_gold, m_nemes, m_gem, m_eye]
    # Mat index shortcuts:
    S, SD, OB, G, N, GEM, EYE = 0, 1, 2, 3, 4, 5, 6

    bm = bmesh.new()

    # =========================================================================
    # 1. BỆ ĐÁ CHẠM KHẮC (z = 0.00..0.90m, chân đế 1.40m x 1.54m)
    # =========================================================================
    add_lofted_rings(bm, [
        make_oct_ring(0.0, 0.0, 0.00, 0.70, 0.77, 0.12),
        make_oct_ring(0.0, 0.0, 0.22, 0.68, 0.75, 0.14),
        make_oct_ring(0.0, 0.0, 0.30, 0.62, 0.69, 0.16),
    ], mat_idx=S)
    # 4 góc nẹp vàng bảo vệ chân bệ
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(bm, (sx * 0.63, sy * 0.70, 0.14), (0.15, 0.15, 0.28), mat_idx=G)

    # Đường gờ cavetto vàng tỏa ra rồi thắt vào tầng trên
    add_lofted_rings(bm, [
        make_oct_ring(0.0, 0.0, 0.30, 0.62, 0.69, 0.16),
        make_oct_ring(0.0, 0.0, 0.39, 0.69, 0.76, 0.14),
        make_oct_ring(0.0, 0.0, 0.45, 0.60, 0.66, 0.16),
    ], mat_idx=G)

    # Thân bệ tầng trên
    add_lofted_rings(bm, [
        make_oct_ring(0.0, 0.0, 0.45, 0.56, 0.62, 0.14),
        make_oct_ring(0.0, 0.0, 0.84, 0.53, 0.59, 0.14),
    ], mat_idx=S)
    # Tấm đá sậm ốp hông/sau bệ & bia vàng gắn ngọc ở mặt trước (-Y)
    add_box(bm, (-0.545, 0.0, 0.64), (0.04, 0.76, 0.28), mat_idx=SD)
    add_box(bm, (0.545, 0.0, 0.64), (0.04, 0.76, 0.28), mat_idx=SD)
    add_box(bm, (0.0, 0.605, 0.64), (0.68, 0.04, 0.28), mat_idx=SD)
    # Bia cartouche mặt trước (-Y)
    add_box(bm, (0.0, -0.61, 0.64), (0.54, 0.05, 0.30), mat_idx=G)
    add_box(bm, (0.0, -0.63, 0.64), (0.38, 0.03, 0.20), mat_idx=SD)
    add_faceted_gem(bm, (0.0, -0.64, 0.64), (0.14, 0.08, 0.16), mat_idx=GEM, rot_z=0.0)

    # Mặt bệ trên nẹp vàng rộng đỡ ngai & cây quyền trượng (x in [-0.61, +0.61], y in [-0.66, +0.66])
    add_lofted_rings(bm, [
        make_oct_ring(0.0, 0.0, 0.84, 0.59, 0.64, 0.14),
        make_oct_ring(0.0, 0.0, 0.90, 0.61, 0.66, 0.14),
    ], mat_idx=G)
    # Bục kê chân mặt trước
    add_box(bm, (0.0, -0.39, 0.94), (0.72, 0.34, 0.08), mat_idx=S)
    add_box(bm, (0.0, -0.55, 0.95), (0.74, 0.06, 0.10), mat_idx=G)

    # =========================================================================
    # 2. NGAI VÀNG PHARAOH (z = 0.90..2.42m)
    # =========================================================================
    # Khối ghế ngồi & viền vàng
    add_tapered_prism(bm, (0.0, 0.16, 0.90), (0.0, 0.16, 1.50), 0.94, 0.72, 0.92, 0.70, mat_idx=S)
    add_box(bm, (0.0, 0.16, 1.49), (0.94, 0.72, 0.06), mat_idx=G)
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 0.465, 0.16, 1.20), (0.03, 0.52, 0.40), mat_idx=SD)

    # Hai tay vịn ngai & đầu cuộn vàng
    for sx in (-1.0, 1.0):
        add_tapered_prism(bm, (sx * 0.39, 0.08, 1.50), (sx * 0.39, 0.08, 1.74), 0.14, 0.72, 0.13, 0.70, mat_idx=S)
        add_cylinder_seg(bm, (sx * 0.39 - 0.075, -0.26, 1.74), (sx * 0.39 + 0.075, -0.26, 1.74), 0.085, 0.085, segs=8, mat_idx=G)
        add_box(bm, (sx * 0.39, 0.10, 1.76), (0.14, 0.68, 0.05), mat_idx=G)

    # Tựa lưng ngai & mái vòm cavetto Ai Cập cong về sau (+Y)
    add_tapered_prism(bm, (0.0, 0.39, 1.50), (0.0, 0.39, 2.30), 0.92, 0.24, 0.86, 0.22, mat_idx=S)
    add_box(bm, (0.0, 0.275, 1.92), (0.64, 0.04, 0.68), mat_idx=SD)
    add_box(bm, (0.0, 0.505, 1.92), (0.66, 0.04, 0.68), mat_idx=SD)
    # Viền cột dọc 2 bên lưng ngai
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 0.41, 0.38, 1.92), (0.09, 0.26, 0.78), mat_idx=G)
    # Mào cavetto cong phía trên lưng ngai
    add_lofted_rings(bm, [
        make_oct_ring(0.0, 0.39, 2.28, 0.44, 0.13, 0.15),
        make_oct_ring(0.0, 0.42, 2.38, 0.50, 0.17, 0.15),
        make_oct_ring(0.0, 0.44, 2.44, 0.48, 0.15, 0.15),
    ], mat_idx=G)

    # =========================================================================
    # 3. CƠ THỂ THẦN ANUBIS NGỒI NGAI (obsidian + khố nemes + trang sức vàng)
    # =========================================================================
    # Chân, cẳng chân & cổ chân vàng
    for sx in (-1.0, 1.0):
        # Bàn chân đặt trên bục
        add_lofted_rings(bm, [
            make_oct_ring(sx * 0.17, -0.43, 0.98, 0.085, 0.15, 0.25),
            make_oct_ring(sx * 0.17, -0.42, 1.04, 0.080, 0.14, 0.28),
            make_oct_ring(sx * 0.17, -0.37, 1.10, 0.068, 0.08, 0.32),
        ], mat_idx=OB)
        # Vòng cổ chân vàng
        add_cylinder_seg(bm, (sx * 0.17, -0.36, 1.09), (sx * 0.17, -0.36, 1.17), 0.074, 0.072, segs=8, mat_idx=G)
        # Cẳng chân điêu khắc thon
        add_lofted_rings(bm, [
            make_oct_ring(sx * 0.17, -0.36, 1.16, 0.066, 0.072, 0.36),
            make_oct_ring(sx * 0.17, -0.35, 1.38, 0.086, 0.095, 0.36),
            make_oct_ring(sx * 0.17, -0.36, 1.56, 0.082, 0.088, 0.36),
        ], mat_idx=OB)
        # Đệm gối giáp vàng & đùi vươn ngang trên mặt ngai
        add_cylinder_seg(bm, (sx * 0.17, -0.39, 1.56), (sx * 0.17, -0.02, 1.58), 0.102, 0.112, segs=8, mat_idx=OB)
        add_faceted_gem(bm, (sx * 0.17, -0.44, 1.57), (0.16, 0.10, 0.16), mat_idx=G)

    # Khố sọc Shendyt bọc hông đùi + thắt lưng vàng + mặt dây chuyền bọ hung ngọc lam + tà trước
    add_lofted_rings(bm, [
        make_oct_ring(0.0, -0.10, 1.44, 0.30, 0.25, 0.28),
        make_oct_ring(0.0, -0.08, 1.56, 0.29, 0.24, 0.28),
        make_oct_ring(0.0, -0.04, 1.66, 0.26, 0.21, 0.30),
    ], mat_idx=N)
    # Thắt lưng vàng Hoàng gia
    add_lofted_rings(bm, [
        make_oct_ring(0.0, -0.03, 1.64, 0.265, 0.215, 0.30),
        make_oct_ring(0.0, -0.02, 1.74, 0.250, 0.200, 0.30),
    ], mat_idx=G)
    add_faceted_gem(bm, (0.0, -0.23, 1.69), (0.12, 0.06, 0.12), mat_idx=GEM)
    # Tà khố buông rủ giữa 2 đầu gối
    add_tapered_prism(bm, (0.0, -0.27, 1.14), (0.0, -0.23, 1.65), 0.20, 0.07, 0.15, 0.06, mat_idx=G)
    add_tapered_prism(bm, (0.0, -0.28, 1.16), (0.0, -0.24, 1.63), 0.14, 0.08, 0.10, 0.07, mat_idx=N)

    # Thân trên V-taper (obsidian) với khối cơ ngực rõ nét
    add_lofted_rings(bm, [
        make_oct_ring(0.0, 0.01, 1.72, 0.22, 0.16, 0.34),
        make_oct_ring(0.0, 0.02, 1.94, 0.26, 0.17, 0.36),
        make_oct_ring(0.0, 0.01, 2.22, 0.34, 0.20, 0.38),
        make_oct_ring(0.0, 0.02, 2.39, 0.37, 0.19, 0.40),
        make_oct_ring(0.0, 0.03, 2.49, 0.21, 0.15, 0.38),
    ], mat_idx=OB)
    # Khối ngực vát 2 bên
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 0.14, -0.17, 2.18), (0.20, 0.07, 0.20), mat_idx=OB, rot_euler=(0.14, -sx * 0.08, sx * 0.16))

    # Vòng cổ Usekh 3 tầng (vàng - lam - vàng) + ngọc trước ngực
    for r_idx, (z0, z1, rx, ry, m_u) in enumerate([
        (2.38, 2.47, 0.27, 0.21, G),
        (2.30, 2.40, 0.31, 0.23, N),
        (2.22, 2.32, 0.34, 0.25, G),
    ]):
        add_lofted_rings(bm, [
            make_oct_ring(0.0, 0.00, z0, rx, ry, 0.36),
            make_oct_ring(0.0, 0.01, z1, rx - 0.03, ry - 0.02, 0.36),
        ], mat_idx=m_u)
    add_faceted_gem(bm, (0.0, -0.25, 2.24), (0.11, 0.06, 0.14), mat_idx=GEM)

    # Cánh tay trái (-X): hạ từ vai xuống đặt bàn tay lên đùi trái
    l_sh = Vector((-0.36, 0.02, 2.34))
    l_el = Vector((-0.40, 0.05, 1.92))
    l_wr = Vector((-0.26, -0.26, 1.72))
    l_hd = Vector((-0.20, -0.37, 1.67))
    add_faceted_gem(bm, l_sh, (0.20, 0.20, 0.20), mat_idx=OB)
    add_cylinder_seg(bm, l_sh, l_el, 0.088, 0.076, segs=8, mat_idx=OB)
    add_cylinder_seg(bm, l_sh.lerp(l_el, 0.48), l_sh.lerp(l_el, 0.64), 0.092, 0.092, segs=8, mat_idx=G)
    add_faceted_gem(bm, l_el, (0.15, 0.15, 0.15), mat_idx=OB)
    add_cylinder_seg(bm, l_el, l_wr, 0.072, 0.058, segs=8, mat_idx=OB)
    add_cylinder_seg(bm, l_el.lerp(l_wr, 0.72), l_wr, 0.072, 0.066, segs=8, mat_idx=G)
    add_tapered_prism(bm, l_wr, l_hd, 0.11, 0.07, 0.10, 0.06, mat_idx=OB)

    # Cánh tay phải (+X): vươn ra trước nắm chặt cây quyền trượng Ankh tại (0.50, -0.42, 2.02)
    r_sh = Vector((0.36, 0.02, 2.34))
    r_el = Vector((0.44, -0.02, 1.94))
    r_wr = Vector((0.49, -0.34, 2.00))
    r_fist = Vector((0.50, -0.42, 2.02))
    add_faceted_gem(bm, r_sh, (0.20, 0.20, 0.20), mat_idx=OB)
    add_cylinder_seg(bm, r_sh, r_el, 0.088, 0.076, segs=8, mat_idx=OB)
    add_cylinder_seg(bm, r_sh.lerp(r_el, 0.48), r_sh.lerp(r_el, 0.64), 0.092, 0.092, segs=8, mat_idx=G)
    add_faceted_gem(bm, r_el, (0.15, 0.15, 0.15), mat_idx=OB)
    add_cylinder_seg(bm, r_el, r_wr, 0.072, 0.058, segs=8, mat_idx=OB)
    add_cylinder_seg(bm, r_el.lerp(r_wr, 0.70), r_wr, 0.074, 0.068, segs=8, mat_idx=G)
    # Nắm tay bao quanh trục trượng
    add_lofted_rings(bm, [
        make_oct_ring(r_fist.x, r_fist.y, r_fist.z - 0.065, 0.078, 0.082, 0.30),
        make_oct_ring(r_fist.x, r_fist.y, r_fist.z + 0.065, 0.078, 0.082, 0.30),
    ], mat_idx=OB)

    # =========================================================================
    # 4. ĐẦU CHÓ RỪNG ANUBIS, TAI NHỌN, MẮT SÁNG & MŨ HOÀNG GIA NEMES
    # =========================================================================
    # Cổ & gáy obsidian
    add_lofted_rings(bm, [
        make_oct_ring(0.0, 0.02, 2.46, 0.14, 0.13, 0.38),
        make_oct_ring(0.0, 0.01, 2.68, 0.125, 0.12, 0.38),
    ], mat_idx=OB)

    # Hộp sọ điêu khắc & gò má
    add_lofted_rings(bm, [
        make_oct_ring(0.0, -0.02, 2.64, 0.155, 0.175, 0.34),
        make_oct_ring(0.0, -0.05, 2.78, 0.180, 0.210, 0.32),
        make_oct_ring(0.0, -0.03, 2.91, 0.172, 0.195, 0.32),
        make_oct_ring(0.0, 0.00, 3.01, 0.135, 0.155, 0.34),
    ], mat_idx=OB)

    # Mõm sói Anubis vươn dài sắc nét về phía trước (-Y = -0.14 .. -0.52)
    def snout_ring(yc, zc, rx, rz, top_flat=0.65):
        return [
            (-rx, yc, zc - rz * 0.72),
            (rx, yc, zc - rz * 0.72),
            (rx * 0.95, yc, zc + rz * 0.42),
            (rx * top_flat, yc, zc + rz),
            (-rx * top_flat, yc, zc + rz),
            (-rx * 0.95, yc, zc + rz * 0.42),
        ]

    # Nối mõm theo trục Y từ -0.14 ra -0.52
    add_lofted_rings(bm, [
        snout_ring(-0.52, 2.74, 0.052, 0.045, 0.55),
        snout_ring(-0.46, 2.75, 0.072, 0.062, 0.58),
        snout_ring(-0.32, 2.77, 0.095, 0.078, 0.62),
        snout_ring(-0.15, 2.79, 0.130, 0.095, 0.68),
    ], mat_idx=OB)
    # Chóp mũi & sống mũi nhẹ
    add_faceted_gem(bm, (0.0, -0.525, 2.765), (0.068, 0.055, 0.055), mat_idx=SD)
    # Hàm dưới & bộ râu vàng Pharaoh dưới cằm
    add_lofted_rings(bm, [
        snout_ring(-0.46, 2.665, 0.048, 0.028, 0.75),
        snout_ring(-0.32, 2.665, 0.072, 0.036, 0.75),
        snout_ring(-0.14, 2.665, 0.095, 0.045, 0.75),
    ], mat_idx=OB)
    add_tapered_prism(bm, (0.0, -0.37, 2.40), (0.0, -0.35, 2.65), 0.065, 0.065, 0.042, 0.048, mat_idx=G)

    # Hai mắt phát sáng hổ phách & đường kẻ mắt Horus bằng vàng
    for sx in (-1.0, 1.0):
        add_faceted_gem(bm, (sx * 0.118, -0.195, 2.845), (0.062, 0.042, 0.042), mat_idx=EYE)
        add_box(bm, (sx * 0.145, -0.155, 2.842), (0.025, 0.115, 0.020), mat_idx=G, rot_euler=(0.08, 0.0, sx * 0.30))
        add_box(bm, (sx * 0.115, -0.195, 2.882), (0.072, 0.068, 0.018), mat_idx=G, rot_euler=(-0.12, sx * 0.18, 0.0))

    # Đôi tai Anubis cao vút nhọn sắc sảo (z = 2.94..3.53) + hốc tai trong màu vàng
    for sx in (-1.0, 1.0):
        ex = sx * 0.135
        add_lofted_rings(bm, [
            [(ex - 0.068, 0.03, 2.93), (ex + 0.068, 0.03, 2.93), (ex + 0.055, 0.11, 2.93), (ex - 0.055, 0.11, 2.93)],
            [(ex - 0.062, 0.01, 3.12), (ex + 0.062, 0.01, 3.12), (ex + 0.050, 0.12, 3.12), (ex - 0.050, 0.12, 3.12)],
            [(ex - 0.042, 0.02, 3.34), (ex + 0.042, 0.02, 3.34), (ex + 0.034, 0.11, 3.34), (ex - 0.034, 0.11, 3.34)],
            [(ex - 0.012, 0.05, 3.53), (ex + 0.012, 0.05, 3.53), (ex + 0.010, 0.09, 3.53), (ex - 0.010, 0.09, 3.53)],
        ], mat_idx=OB)
        # Lớp mạ vàng lòng tai mặt trước (-Y)
        add_tapered_prism(bm, (ex, 0.005, 3.00), (ex, 0.045, 3.43), 0.068, 0.024, 0.014, 0.014, mat_idx=G)

    # Mũ khăn Nemes Hoàng gia sọc vàng/ngọc lam bao sau gáy, tỏa 2 cánh bên và buông 2 dải trước ngực
    # Vòm mũ phía sau cặp tai
    add_lofted_rings(bm, [
        make_oct_ring(0.0, 0.08, 2.66, 0.24, 0.17, 0.30),
        make_oct_ring(0.0, 0.06, 2.86, 0.27, 0.18, 0.28),
        make_oct_ring(0.0, 0.04, 2.98, 0.22, 0.17, 0.30),
        make_oct_ring(0.0, 0.05, 3.04, 0.15, 0.13, 0.34),
    ], mat_idx=N)
    # Vòng trán vàng & Rắn thần Uraeus + viên ngọc giữa trán
    add_lofted_rings(bm, [
        make_oct_ring(0.0, -0.02, 2.885, 0.185, 0.195, 0.32),
        make_oct_ring(0.0, -0.02, 2.945, 0.180, 0.190, 0.32),
    ], mat_idx=G)
    # Uraeus cobra hood & crest
    add_cylinder_seg(bm, (0.0, -0.215, 2.91), (0.0, -0.235, 3.08), 0.026, 0.020, segs=6, mat_idx=G)
    add_box(bm, (0.0, -0.235, 3.06), (0.085, 0.032, 0.095), mat_idx=G, rot_euler=(0.18, 0.0, 0.0))
    add_cylinder_seg(bm, (0.0, -0.235, 3.10), (0.0, -0.265, 3.14), 0.022, 0.012, segs=6, mat_idx=G)
    add_faceted_gem(bm, (0.0, -0.248, 3.04), (0.045, 0.035, 0.055), mat_idx=GEM)

    # Hai cánh quạt Nemes tỏa rộng 2 bên đầu (tạo hình khối đặc trưng tượng Pharaoh)
    for sx in (-1.0, 1.0):
        add_lofted_rings(bm, [
            [
                (sx * 0.16, -0.05, 2.52),
                (sx * 0.34, 0.02, 2.58),
                (sx * 0.36, 0.16, 2.58),
                (sx * 0.16, 0.18, 2.52),
            ],
            [
                (sx * 0.17, -0.09, 2.75),
                (sx * 0.45, -0.02, 2.76),
                (sx * 0.44, 0.16, 2.76),
                (sx * 0.17, 0.21, 2.75),
            ],
            [
                (sx * 0.14, -0.10, 2.93),
                (sx * 0.34, -0.04, 2.93),
                (sx * 0.32, 0.14, 2.93),
                (sx * 0.14, 0.18, 2.93),
            ],
        ], mat_idx=N)
        # Dải khăn Nemes rủ trước ngực (chest lappet) + đầu mũ vàng
        add_tapered_prism(bm, (sx * 0.22, -0.20, 2.15), (sx * 0.25, -0.14, 2.66), 0.11, 0.08, 0.15, 0.10, mat_idx=N)
        add_box(bm, (sx * 0.22, -0.205, 2.12), (0.115, 0.085, 0.06), mat_idx=G)

    # Đuôi khăn Nemes sau gáy
    add_tapered_prism(bm, (0.0, 0.18, 2.18), (0.0, 0.16, 2.76), 0.14, 0.09, 0.20, 0.10, mat_idx=N)
    add_box(bm, (0.0, 0.18, 2.16), (0.15, 0.10, 0.06), mat_idx=G)

    # =========================================================================
    # 5. QUYỀN TRƯỢNG ANKH PHARAOH (x = +0.50, y = -0.42, z = 0.90..3.56m)
    # =========================================================================
    sx_s, sy_s = 0.50, -0.42
    # Đế tiếp đất trên mặt vàng pedestal
    add_cylinder_seg(bm, (sx_s, sy_s, 0.90), (sx_s, sy_s, 0.99), 0.078, 0.056, segs=8, mat_idx=G)
    # Thân trượng bát giác vàng + các đốt vòng sậm nổi khối
    add_cylinder_seg(bm, (sx_s, sy_s, 0.98), (sx_s, sy_s, 3.12), 0.044, 0.044, segs=8, mat_idx=G)
    for rz in (1.42, 1.88, 2.16, 2.62, 3.04):
        add_cylinder_seg(bm, (sx_s, sy_s, rz), (sx_s, sy_s, rz + 0.06), 0.056, 0.056, segs=8, mat_idx=SD)
    # Đài hoa sen vàng ở đầu trượng
    add_lofted_rings(bm, [
        make_oct_ring(sx_s, sy_s, 3.10, 0.052, 0.052, 0.35),
        make_oct_ring(sx_s, sy_s, 3.19, 0.095, 0.095, 0.35),
        make_oct_ring(sx_s, sy_s, 3.23, 0.068, 0.068, 0.35),
    ], mat_idx=G)
    # Thanh ngang chữ thập Ankh & trụ đứng
    add_box(bm, (sx_s, sy_s, 3.27), (0.28, 0.062, 0.062), mat_idx=G)
    add_box(bm, (sx_s - 0.155, sy_s, 3.27), (0.04, 0.074, 0.074), mat_idx=G)
    add_box(bm, (sx_s + 0.155, sy_s, 3.27), (0.04, 0.074, 0.074), mat_idx=G)
    # Vòng lặp Ankh tạo từ các thanh đa giác ôm viên ngọc lam phát sáng trung tâm
    ankh_pts = [
        (sx_s - 0.035, sy_s, 3.29),
        (sx_s - 0.115, sy_s, 3.41),
        (sx_s - 0.070, sy_s, 3.52),
        (sx_s, sy_s, 3.56),
        (sx_s + 0.070, sy_s, 3.52),
        (sx_s + 0.115, sy_s, 3.41),
        (sx_s + 0.035, sy_s, 3.29),
    ]
    for ai in range(len(ankh_pts) - 1):
        add_cylinder_seg(bm, ankh_pts[ai], ankh_pts[ai + 1], 0.028, 0.028, segs=6, mat_idx=G)
    add_faceted_gem(bm, (sx_s, sy_s, 3.42), (0.125, 0.095, 0.155), mat_idx=GEM)

    # Chuẩn hóa pháp tuyến, UV và đáy đặt sát z = 0.0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_uvs(bm)

    mesh = bpy.data.meshes.new("PyramidStatue_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    for m in mats:
        mesh.materials.append(m)

    obj = bpy.data.objects.new("PyramidStatue", mesh)
    col.objects.link(obj)
    for poly in obj.data.polygons:
        poly.use_smooth = False

    min_z = min(v.co.z for v in obj.data.vertices)
    if abs(min_z) > 1e-4:
        for v in obj.data.vertices:
            v.co.z -= min_z
        obj.data.update()

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "pyramid_statue.blend"))
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "pyramid_statue.glb"),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
    )
    print(f"DONE pyramid_statue ({len(obj.data.polygons)} polys)")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build_statue()
