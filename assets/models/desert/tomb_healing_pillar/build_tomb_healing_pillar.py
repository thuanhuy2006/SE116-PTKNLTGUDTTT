"""
Tạo asset 3D: Trụ Hồi Máu Cát — Khối Đá Sa Thạch Tự Nhiên Phong Hóa Với Đúng 4 Khe Nứt Mảnh
Thư mục nguồn: assets/models/desert/tomb_healing_pillar/
Đầu ra:
  - tex_pillar_sand.png       (512x512 cát sa mạc gợn sóng quanh chân)
  - tex_pillar_sandstone.png  (512x512 đá sa thạch tự nhiên sạch sẽ, không vẽ vết nứt thừa)
  - tex_pillar_crack.png      (512x512 lòng rãnh nứt nâu sa thạch sẫm tự nhiên)
  - tex_pillar_gold.png       (512x512 đồng vàng cổ sứt vỡ)
  - tex_pillar_crystal.png    (512x512 pha lê & mạch cổ ngữ xanh ngọc lục bảo)
  - tomb_healing_pillar.blend
  - tomb_healing_pillar.glb
Quy ước:
  - Blender min_z = 0.0 (Godot min_y = 0.0), tâm tại X=0, Y=0.
  - 6 object: Tier_0 .. Tier_4 (5 mảng khóa khít nhau qua đúng 4 khe nứt mảnh) + CrystalCore.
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
    grid[-1, :] = grid[0, :]
    grid[:, -1] = grid[:, 0]
    pil_l = Image.fromarray((grid * 255).astype(np.uint8), mode="L")
    resized = pil_l.resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(resized, dtype=np.float32) / 255.0


def generate_textures():
    S = 512
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)

    # 1. tex_pillar_sand.png — Cát sa mạc gợn sóng ấm áp
    n_macro = _noise_grid(S, S, 48, 5101)
    n_mid = _noise_grid(S, S, 12, 5102)
    n_fine = _noise_grid(S, S, 3, 5103)
    ripple = np.sin((yy / S) * 14.0 * math.pi + np.sin((xx / S) * 4.0 * math.pi) * 1.4 + n_macro * 2.4) * 0.045
    sand_arr = np.zeros((S, S, 3), dtype=np.float32)
    sand_arr[..., 0] = 0.88 + (n_macro - 0.5) * 0.10 + (n_mid - 0.5) * 0.06 + (n_fine - 0.5) * 0.05 + ripple
    sand_arr[..., 1] = 0.72 + (n_macro - 0.5) * 0.08 + (n_mid - 0.5) * 0.05 + (n_fine - 0.5) * 0.04 + ripple * 0.85
    sand_arr[..., 2] = 0.44 + (n_macro - 0.5) * 0.06 + (n_mid - 0.5) * 0.04 + (n_fine - 0.5) * 0.03 + ripple * 0.55
    sand_p = os.path.join(OUT_DIR, "tex_pillar_sand.png")
    Image.fromarray(np.clip(sand_arr * 255, 0, 255).astype(np.uint8), mode="RGB").save(sand_p)

    # 2. tex_pillar_sandstone.png — Đá sa thạch tự nhiên phong hóa theo tầng địa chất, không vẽ nứt thừa
    st_macro = _noise_grid(S, S, 40, 5201)
    st_mid = _noise_grid(S, S, 12, 5202)
    st_fine = _noise_grid(S, S, 3, 5203)
    strata = np.sin((yy / S) * 11.0 * math.pi + st_macro * 2.6) * 0.038
    st_arr = np.zeros((S, S, 3), dtype=np.float32)
    st_arr[..., 0] = 0.78 + (st_macro - 0.5) * 0.15 + (st_mid - 0.5) * 0.09 + (st_fine - 0.5) * 0.04 + strata
    st_arr[..., 1] = 0.60 + (st_macro - 0.5) * 0.12 + (st_mid - 0.5) * 0.07 + (st_fine - 0.5) * 0.03 + strata * 0.8
    st_arr[..., 2] = 0.37 + (st_macro - 0.5) * 0.08 + (st_mid - 0.5) * 0.05 + (st_fine - 0.5) * 0.02 + strata * 0.5
    stone_img = Image.fromarray(np.clip(st_arr * 255, 0, 255).astype(np.uint8), mode="RGB").filter(ImageFilter.SMOOTH)
    sandstone_p = os.path.join(OUT_DIR, "tex_pillar_sandstone.png")
    stone_img.save(sandstone_p)

    # 3. tex_pillar_crack.png — Nâu sa thạch sẫm tự nhiên (mềm mại, không gắt đen)
    cn = _noise_grid(S, S, 16, 5301)
    crack_arr = np.zeros((S, S, 3), dtype=np.float32)
    crack_arr[..., 0] = 0.36 + (cn - 0.5) * 0.08
    crack_arr[..., 1] = 0.25 + (cn - 0.5) * 0.06
    crack_arr[..., 2] = 0.15 + (cn - 0.5) * 0.04
    crack_p = os.path.join(OUT_DIR, "tex_pillar_crack.png")
    Image.fromarray(np.clip(crack_arr * 255, 0, 255).astype(np.uint8), mode="RGB").save(crack_p)

    # 4. tex_pillar_gold.png — Đồng vàng cổ trầm màu
    gn = _noise_grid(S, S, 18, 5401)
    gf = _noise_grid(S, S, 4, 5402)
    g_arr = np.zeros((S, S, 3), dtype=np.float32)
    g_arr[..., 0] = 0.78 + (gn - 0.5) * 0.12 + (gf - 0.5) * 0.06
    g_arr[..., 1] = 0.59 + (gn - 0.5) * 0.10 + (gf - 0.5) * 0.05
    g_arr[..., 2] = 0.21 + (gn - 0.5) * 0.07 + (gf - 0.5) * 0.03
    gold_img = Image.fromarray(np.clip(g_arr * 255, 0, 255).astype(np.uint8), mode="RGB")
    gold_p = os.path.join(OUT_DIR, "tex_pillar_gold.png")
    gold_img.save(gold_p)

    # 5. tex_pillar_crystal.png — Pha lê & mạch cổ ngữ xanh ngọc lục bảo
    crn = _noise_grid(S, S, 24, 5501)
    dist_y = np.abs((yy / (S - 1)) - 0.5) * 2.0
    core_glow = np.clip(1.0 - dist_y * 0.68, 0.0, 1.0)
    c_arr = np.zeros((S, S, 3), dtype=np.float32)
    c_arr[..., 0] = 0.16 + core_glow * 0.44 + (crn - 0.5) * 0.08
    c_arr[..., 1] = 0.88 + core_glow * 0.12 + (crn - 0.5) * 0.06
    c_arr[..., 2] = 0.78 + core_glow * 0.18 + (crn - 0.5) * 0.08
    crystal_p = os.path.join(OUT_DIR, "tex_pillar_crystal.png")
    Image.fromarray(np.clip(c_arr * 255, 0, 255).astype(np.uint8), mode="RGB").save(crystal_p)

    return sand_p, sandstone_p, crack_p, gold_p, crystal_p


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_pillar_sand.png"),
        os.path.join(OUT_DIR, "tex_pillar_sandstone.png"),
        os.path.join(OUT_DIR, "tex_pillar_crack.png"),
        os.path.join(OUT_DIR, "tex_pillar_gold.png"),
        os.path.join(OUT_DIR, "tex_pillar_crystal.png"),
    )


def make_mat(name, base_img_path, roughness=0.88, metallic=0.0, tint=(1.0, 1.0, 1.0, 1.0), emissive_path=None, emissive_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")

    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(base_img_path)
    tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.20

    if emissive_path and emissive_strength > 0.0:
        etx = nt.nodes.new("ShaderNodeTexImage")
        etx.image = bpy.data.images.load(emissive_path)
        etx.image.pack()
        nt.links.new(etx.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emissive_strength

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


# ------------------------------------------------------------------
# Hình khối Đá Sa Mạc Tự Nhiên (mặt cắt bất đối xứng + cong trục nhẹ + phình thắt tự nhiên)
# ------------------------------------------------------------------
# 9 góc bất đối xứng tạo mảng đá phẳng rộng xen sống đá sắc cạnh (trông như đá đẽo/phong hóa thật)
RAW_ANGLE_WEIGHTS = [1.25, 0.72, 1.15, 0.85, 1.30, 0.78, 1.08, 0.92, 0.95]
_total_w = sum(RAW_ANGLE_WEIGHTS)
ANGLES = []
_acc = 0.22
for _w in RAW_ANGLE_WEIGHTS:
    ANGLES.append(_acc)
    _acc += 2.0 * math.pi * (_w / _total_w)
SEGS = len(ANGLES)

Z_MIN_ROCK = 0.02
Z_MAX_ROCK = 3.12

# Độ cao đỉnh nhấp nhô tự nhiên trên ngọn đá (Tier_4)
TOP_SPIRES = [0.18, 0.02, -0.05, 0.24, 0.04, -0.03, 0.20, 0.00, 0.08]


def rock_center_xy(z):
    """Độ uốn tự nhiên rất nhẹ để trụ đá đứng thẳng vững vàng."""
    t = max(0.0, min(1.0, (z - Z_MIN_ROCK) / (Z_MAX_ROCK - Z_MIN_ROCK)))
    cx = math.sin(t * math.pi * 1.15) * 0.018
    cy = math.sin(t * math.pi * 1.55 + 0.6) * 0.015
    return cx, cy


def rock_radius(z, idx):
    """Bán kính cột đá đứng thẳng tự nhiên (thuôn rất nhẹ ~14%, không vát chóp mạnh)."""
    t = max(0.0, min(1.0, (z - Z_MIN_ROCK) / (Z_MAX_ROCK - Z_MIN_ROCK)))
    ang = ANGLES[idx]

    # Thân trụ đứng thẳng (~0.55m dưới -> ~0.47m trên), chỉ loe nhẹ sát chân đất
    base_r = 0.55 * (1.0 - t * 0.14)
    root_flare = max(0.0, (0.18 - t) / 0.18) ** 1.3 * 0.08
    strata_sway = math.sin(t * math.pi * 2.4 + 0.4) * 0.028
    shoulder = math.exp(-((t - 0.52) ** 2) / 0.04) * 0.026

    # Mặt đá lồi lõm tự nhiên dọc thân
    radial_var = (
        math.cos(ang * 2.0 + 0.55) * 0.055
        + math.sin(ang * 3.0 - 0.4 + t * 0.75) * 0.042
        + math.cos(ang + 1.2 - t * 0.8) * 0.030
    )
    buttress = 0.0
    if t < 0.18 and idx in (0, 4, 7):
        buttress = ((0.18 - t) / 0.18) * 0.06

    return max(0.24, base_r + root_flare + strata_sway + shoulder + radial_var + buttress)


def rock_point(z, idx, inset=0.0):
    ang = ANGLES[idx]
    cx, cy = rock_center_xy(z)
    r = max(0.08, rock_radius(z, idx) - inset)
    return Vector((cx + math.cos(ang) * r, cy + math.sin(ang) * r, z))


# ------------------------------------------------------------------
# ĐÚNG 4 ĐƯỜNG NỨT MẢNH KHÔNG ĐỀU cắt khối đá thành 5 mảng (Tier_0 .. Tier_4)
# ------------------------------------------------------------------
CRACK_HALF_BAND = 0.008   # Tổng bề rộng miệng khe ~ 1.6cm (mảnh, gọn, tự nhiên)
CRACK_INSET = 0.018       # Vát nhẹ vào 1.8cm tạo đường rạn sắc vừa phải


def cut_z(cut_idx, idx):
    ang = ANGLES[idx]
    if cut_idx == 0:
        return 0.68 + math.cos(ang + 0.4) * 0.08 + math.sin(ang * 2.0) * 0.03
    if cut_idx == 1:
        return 1.38 - math.cos(ang - 0.5) * 0.11 + math.sin(ang * 3.0 + 0.3) * 0.035
    if cut_idx == 2:
        return 1.98 + math.sin(ang + 0.7) * 0.09 - math.cos(ang * 2.0 - 0.4) * 0.038
    if cut_idx == 3:
        return 2.58 - math.sin(ang - 0.2) * 0.10 + math.cos(ang * 3.0 + 1.0) * 0.032
    return Z_MAX_ROCK


def build_rock_slice(bm, tier_idx, mat_stone, mat_crack):
    """
    Cắt đúng mảng `tier_idx` (0..4) từ khối đá tự nhiên:
    - Khe nứt mảnh (±0.008m, sâu 0.018m) tạo đúng 4 vết rạn mảnh tinh tế.
    - Đóng kín đáy & đỉnh của mọi mảng.
    """
    slices = []

    if tier_idx == 0:
        slices.append((lambda i: Z_MIN_ROCK, 0.0))
        slices.append((lambda i: 0.22, 0.0))
        slices.append((lambda i: 0.44, 0.0))
    else:
        c_bot = tier_idx - 1
        slices.append((lambda i, c=c_bot: cut_z(c, i), CRACK_INSET))
        slices.append((lambda i, c=c_bot: cut_z(c, i) + CRACK_HALF_BAND, 0.0))

    if tier_idx == 1:
        slices.append((lambda i: 1.04, 0.0))
    elif tier_idx == 2:
        slices.append((lambda i: 1.68, 0.0))
    elif tier_idx == 3:
        slices.append((lambda i: 2.28, 0.0))

    if tier_idx == 4:
        slices.append((lambda i: 2.86, 0.0))
        # Đỉnh đá vỡ nhấp nhô tự nhiên với các mỏm nhọn ôm viên pha lê
        slices.append((lambda i: Z_MAX_ROCK + TOP_SPIRES[i], 0.0))
    else:
        c_top = tier_idx
        slices.append((lambda i, c=c_top: cut_z(c, i) - CRACK_HALF_BAND, 0.0))
        slices.append((lambda i, c=c_top: cut_z(c, i), CRACK_INSET))

    rings = []
    for z_fn, inset in slices:
        ring = []
        for idx in range(SEGS):
            z = z_fn(idx)
            ring.append(bm.verts.new(rock_point(z, idx, inset=inset)))
        rings.append(ring)

    # Đóng nắp đáy & đỉnh
    f_bot = bm.faces.new(list(reversed(rings[0])))
    f_bot.material_index = mat_crack if tier_idx > 0 else mat_stone

    if tier_idx == 4:
        # Tạo hõm đá trũng nhẹ trên đỉnh Tier 4 để đặt viên pha lê
        cx, cy = rock_center_xy(Z_MAX_ROCK)
        center_pit = bm.verts.new(Vector((cx, cy, Z_MAX_ROCK - 0.14)))
        top_r = rings[-1]
        for i in range(SEGS):
            ni = (i + 1) % SEGS
            f = bm.faces.new([top_r[i], top_r[ni], center_pit])
            f.material_index = mat_stone
    else:
        f_top = bm.faces.new(rings[-1])
        f_top.material_index = mat_crack

    for ri in range(len(rings) - 1):
        a, b = rings[ri], rings[ri + 1]
        is_bot_bevel = (tier_idx > 0 and ri == 0)
        is_top_bevel = (tier_idx < 4 and ri == len(rings) - 2)
        m_idx = mat_crack if (is_bot_bevel or is_top_bevel) else mat_stone
        for i in range(SEGS):
            ni = (i + 1) % SEGS
            f = bm.faces.new([a[i], a[ni], b[ni], b[i]])
            f.material_index = m_idx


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


def _face_frame(idx_face, z):
    i0 = idx_face % SEGS
    i1 = (idx_face + 1) % SEGS
    p0 = rock_point(z, i0)
    p1 = rock_point(z, i1)
    mid = (p0 + p1) * 0.5
    tan = (p1 - p0).normalized()
    return mid, tan


def add_surface_rune_strip(bm, idx_face, z0, z1, width, mat_rune):
    """Mạch cổ ngữ mảnh gọn khảm sát lên mặt đá tự nhiên."""
    m0, t0 = _face_frame(idx_face, z0)
    m1, t1 = _face_frame(idx_face, z1)
    up_dir = (m1 - m0).normalized()
    tan_vec = (t0 + t1).normalized()
    n_out = tan_vec.cross(up_dir).normalized()
    mid = (m0 + m1) * 0.5 + n_out * 0.004
    length = (m1 - m0).length
    rot_m = Matrix((tan_vec, n_out, up_dir)).transposed().to_4x4()
    xf = Matrix.Translation(mid) @ rot_m @ Matrix.Diagonal((width, 0.014, length, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    bmesh.ops.transform(bm, matrix=xf, verts=vs)
    _set_mat(vs, mat_rune)


def add_ankh_relief(bm, idx_face, z_mid, scale, mat_rune):
    """Khảm nổi biểu tượng Ankh mảnh tinh tế bám sát mặt đá."""
    add_surface_rune_strip(bm, idx_face, z_mid - 0.13 * scale, z_mid + 0.05 * scale, 0.030 * scale, mat_rune)

    m_bar, tan_bar = _face_frame(idx_face, z_mid - 0.01 * scale)
    m_up, _ = _face_frame(idx_face, z_mid + 0.12 * scale)
    up_dir = (m_up - m_bar).normalized()
    n_out = tan_bar.cross(up_dir).normalized()
    rot_m = Matrix((tan_bar, n_out, up_dir)).transposed().to_4x4()

    # Thanh ngang
    xf_bar = Matrix.Translation(m_bar + n_out * 0.005) @ rot_m @ Matrix.Diagonal((0.15 * scale, 0.015, 0.030 * scale, 1.0))
    vs_b = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    bmesh.ops.transform(bm, matrix=xf_bar, verts=vs_b)
    _set_mat(vs_b, mat_rune)

    # Vòng trên
    m_top, tan_top = _face_frame(idx_face, z_mid + 0.095 * scale)
    n_top = tan_top.cross(up_dir).normalized()
    rot_t = Matrix((tan_top, n_top, up_dir)).transposed().to_4x4()
    xf_top = Matrix.Translation(m_top + n_top * 0.005) @ rot_t @ Matrix.Diagonal((0.09 * scale, 0.015, 0.09 * scale, 1.0))
    vs_t = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    bmesh.ops.transform(bm, matrix=xf_top, verts=vs_t)
    _set_mat(vs_t, mat_rune)


def add_sand_mound_skirt(bm, mat_sand, mat_stone):
    """Đụn cát tự nhiên ôm chân khối đá (min_z = 0.0)."""
    segs = 18
    rings = []
    ring_defs = [
        (0.00, 0.88, 0.10),
        (0.10, 0.78, 0.08),
        (0.22, 0.66, 0.05),
        (0.34, 0.48, 0.02),
    ]
    for ri, (z_base, rad, wob) in enumerate(ring_defs):
        ring = []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            r_mod = rad + math.sin(ang * 3.0 + ri * 1.1) * wob + math.cos(ang * 5.0 - 0.4) * (wob * 0.5)
            z_mod = z_base
            if ri in (1, 2):
                z_mod += math.sin(ang * 3.0 + 0.8) * 0.055
            ring.append(bm.verts.new(Vector((math.cos(ang) * r_mod, math.sin(ang) * r_mod, z_mod))))
        rings.append(ring)

    faces = [bm.faces.new(list(reversed(rings[0]))), bm.faces.new(rings[-1])]
    for ri in range(len(rings) - 1):
        a, b = rings[ri], rings[ri + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            faces.append(bm.faces.new([a[i], a[ni], b[ni], b[i]]))
    for f in faces:
        f.material_index = mat_sand

    chunks = [
        (0.75, 0.28, 0.11, (0.24, 0.20, 0.17), (0.15, -0.10, 0.35)),
        (-0.77, 0.31, 0.11, (0.22, 0.21, 0.16), (-0.12, 0.14, 1.10)),
        (0.30, -0.79, 0.10, (0.21, 0.23, 0.15), (0.10, 0.12, -0.60)),
        (-0.50, -0.67, 0.12, (0.26, 0.20, 0.18), (-0.14, -0.12, 0.80)),
    ]
    for px, py, pz, sz, rot in chunks:
        add_box(bm, (px, py, pz), sz, mat_idx=mat_stone, rot_euler=rot, bevel=0.024)


def apply_triplanar_uvs(bm, world_scale=0.85):
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * world_scale + 0.5, co.y * world_scale + 0.5
            elif ax >= ay:
                u, v = co.y * world_scale + 0.5, co.z * world_scale
            else:
                u, v = co.x * world_scale + 0.5, co.z * world_scale
            loop[uv_layer].uv = (u, v)


def finalize_mesh_object(name, bm, materials, collection):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_triplanar_uvs(bm)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    for m in materials:
        mesh.materials.append(m)

    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    for poly in obj.data.polygons:
        poly.use_smooth = False
    return obj


def build_pillar():
    sand_p, sandstone_p, crack_p, gold_p, crystal_p = ensure_textures()

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    col = scene.collection

    mat_sand = make_mat("Mat_Sand", sand_p, roughness=0.94, metallic=0.0, tint=(0.90, 0.75, 0.48, 1.0))
    mat_stone = make_mat("Mat_Sandstone", sandstone_p, roughness=0.88, metallic=0.0, tint=(0.78, 0.61, 0.38, 1.0))
    mat_crack = make_mat("Mat_Crack", crack_p, roughness=0.95, metallic=0.0, tint=(0.36, 0.25, 0.15, 1.0))
    mat_gold = make_mat("Mat_Gold", gold_p, roughness=0.46, metallic=0.66, tint=(0.80, 0.61, 0.22, 1.0))
    mat_crystal = make_mat(
        "Mat_Crystal",
        crystal_p,
        roughness=0.14,
        metallic=0.08,
        tint=(0.24, 0.96, 0.86, 1.0),
        emissive_path=crystal_p,
        emissive_strength=2.6,
    )
    materials = [mat_sand, mat_stone, mat_crack, mat_gold, mat_crystal]
    SAND, STONE, CRACK, GOLD, RUNE = 0, 1, 2, 3, 4

    # ------------------------------------------------------------------
    # TIER 0 (Đáy 0.00 -> vết nứt 0)
    # ------------------------------------------------------------------
    bm0 = bmesh.new()
    add_sand_mound_skirt(bm0, SAND, STONE)
    build_rock_slice(bm0, 0, STONE, CRACK)
    finalize_mesh_object("Tier_0", bm0, materials, col)

    # ------------------------------------------------------------------
    # TIER 1 (Vết nứt 0 -> vết nứt 1)
    # ------------------------------------------------------------------
    bm1 = bmesh.new()
    build_rock_slice(bm1, 1, STONE, CRACK)
    add_ankh_relief(bm1, 2, 1.02, 0.88, RUNE)
    add_surface_rune_strip(bm1, 0, 0.86, 1.16, 0.026, RUNE)
    add_surface_rune_strip(bm1, 5, 0.88, 1.18, 0.024, RUNE)
    finalize_mesh_object("Tier_1", bm1, materials, col)

    # ------------------------------------------------------------------
    # TIER 2 (Vết nứt 1 -> vết nứt 2)
    # ------------------------------------------------------------------
    bm2 = bmesh.new()
    build_rock_slice(bm2, 2, STONE, CRACK)
    add_ankh_relief(bm2, 6, 1.68, 0.84, RUNE)
    add_surface_rune_strip(bm2, 2, 1.52, 1.84, 0.026, RUNE)
    # Một mảnh đồng cổ nhỏ găm hờ vào sườn đá
    m2, t2 = _face_frame(4, 1.68)
    add_box(bm2, (m2.x, m2.y, 1.68), (0.16, 0.08, 0.065), mat_idx=GOLD, rot_euler=(0.08, -0.10, 0.35), bevel=0.010)
    finalize_mesh_object("Tier_2", bm2, materials, col)

    # ------------------------------------------------------------------
    # TIER 3 (Vết nứt 2 -> vết nứt 3)
    # ------------------------------------------------------------------
    bm3 = bmesh.new()
    build_rock_slice(bm3, 3, STONE, CRACK)
    add_ankh_relief(bm3, 2, 2.28, 0.78, RUNE)
    add_surface_rune_strip(bm3, 7, 2.12, 2.42, 0.024, RUNE)
    finalize_mesh_object("Tier_3", bm3, materials, col)

    # ------------------------------------------------------------------
    # TIER 4 (Vết nứt 3 -> đỉnh đá vỡ tự nhiên ~3.12–3.36m)
    # ------------------------------------------------------------------
    bm4 = bmesh.new()
    build_rock_slice(bm4, 4, STONE, CRACK)
    add_surface_rune_strip(bm4, 2, 2.74, 3.00, 0.022, RUNE)
    add_surface_rune_strip(bm4, 6, 2.74, 3.00, 0.022, RUNE)
    # Một mảnh đồng cổ nhỏ kẹt trên vai đá đỉnh
    m4, _ = _face_frame(1, 2.94)
    add_box(bm4, (m4.x, m4.y, 2.94), (0.12, 0.07, 0.06), mat_idx=GOLD, rot_euler=(0.12, 0.14, -0.4), bevel=0.009)
    finalize_mesh_object("Tier_4", bm4, materials, col)

    # ------------------------------------------------------------------
    # CRYSTAL CORE (Z: 3.16 -> 3.88m): Pha lê lục bảo nổi trên hõm đá vỡ + 2 mảnh tinh thể nhỏ
    # ------------------------------------------------------------------
    bmc = bmesh.new()

    def add_octa_crystal(bm_target, center_xyz, rx, ry, h_bot, h_top, segs=6, rot_euler=(0.0, 0.0, 0.0), mat_i=RUNE):
        cx, cy, cz = center_xyz
        xf_c = (
            Matrix.Translation((cx, cy, cz))
            @ Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
        ring_mid, ring_lo, ring_hi = [], [], []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            ca, sa = math.cos(a), math.sin(a)
            ring_mid.append(bm_target.verts.new(xf_c @ Vector((ca * rx, sa * ry, 0.0))))
            ring_lo.append(bm_target.verts.new(xf_c @ Vector((ca * rx * 0.70, sa * ry * 0.70, -h_bot * 0.42))))
            ring_hi.append(bm_target.verts.new(xf_c @ Vector((ca * rx * 0.70, sa * ry * 0.70, h_top * 0.42))))
        apex_top = bm_target.verts.new(xf_c @ Vector((0.0, 0.0, h_top)))
        apex_bot = bm_target.verts.new(xf_c @ Vector((0.0, 0.0, -h_bot)))
        cfaces = []
        for i in range(segs):
            ni = (i + 1) % segs
            cfaces.append(bm_target.faces.new([ring_lo[i], ring_lo[ni], ring_mid[ni], ring_mid[i]]))
            cfaces.append(bm_target.faces.new([ring_mid[i], ring_mid[ni], ring_hi[ni], ring_hi[i]]))
            cfaces.append(bm_target.faces.new([ring_hi[i], ring_hi[ni], apex_top]))
            cfaces.append(bm_target.faces.new([ring_lo[ni], ring_lo[i], apex_bot]))
        for f in cfaces:
            f.material_index = mat_i

    tcx, tcy = rock_center_xy(Z_MAX_ROCK)
    add_octa_crystal(bmc, (tcx, tcy, 3.55), 0.26, 0.24, 0.34, 0.40, segs=6, rot_euler=(0.05, -0.04, 0.42), mat_i=RUNE)
    add_octa_crystal(bmc, (tcx + 0.44, tcy + 0.18, 3.52), 0.068, 0.062, 0.12, 0.15, segs=5, rot_euler=(0.25, 0.15, 0.2), mat_i=RUNE)
    add_octa_crystal(bmc, (tcx - 0.42, tcy - 0.20, 3.66), 0.064, 0.060, 0.12, 0.15, segs=5, rot_euler=(-0.20, -0.18, 0.9), mat_i=RUNE)

    finalize_mesh_object("CrystalCore", bmc, materials, col)

    blend_path = os.path.join(OUT_DIR, "tomb_healing_pillar.blend")
    glb_path = os.path.join(OUT_DIR, "tomb_healing_pillar.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
    )

    total_tris = 0
    for ob in col.objects:
        if ob.type == "MESH":
            total_tris += sum(len(p.vertices) - 2 for p in ob.data.polygons)
    print(f"DONE tomb_healing_pillar ({len(col.objects)} objects, {total_tris} tris) -> {glb_path}")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build_pillar()
