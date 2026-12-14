"""
Tạo asset 3D: Trụ Dây Bùa Kiếm Cổ Đại (Desert Sword Seal Pillar)
Thư mục nguồn: assets/models/desert/desert_sword_seal/
Đầu ra:
  - tex_sword_seal_stone.png (512x512 đá sa thạch khối chạm khắc dải phù điêu Ai Cập)
  - tex_sword_seal_cloth.png (512x512 dải vải bùa đỏ hoàng gia viền chỉ vàng kép & cổ ngữ kiếm)
  - tex_sword_seal_metal.png (512x512 đồng cổ vàng rèn tay có độ bóng và rỉ đồng)
  - desert_sword_seal.blend
  - desert_sword_seal.glb
Tách sẵn 3 mesh object để làm hiệu ứng chém đứt dây bùa trong Godot:
  1. SealPillarBase  (Bệ tam cấp bát giác + trụ xẻ rãnh 4 góc + 4 mặt biểu tượng Thanh Kiếm đồng phát sáng ngọc + 4 chấu đài sen uốn cong)
  2. SealWraps       (2 dải băng bùa 12 cạnh đan chéo nghiêng viền đồng + đai thắt lưng + 4 đuôi vải lượn sóng đuôi én + 4 khóa ấn ngọc đỏ rực)
  3. SealCoreCrystal (Tinh thể lưỡi kiếm 8 cạnh lơ lửng + 2 vòng astrolabe vàng đan chéo)
Quy ước: min_z = 0.0 (Godot min_y = 0.0), mặt chính hướng Blender -Y (Godot +Z).
Kích thước mục tiêu (Godot X × Y × Z): ~1.85m × ~3.55m × ~1.85m.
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


def generate_textures():
    S = 512

    # 1. tex_sword_seal_stone.png: Đá sa thạch khối với rãnh vữa, vát sáng & 2 dải phù điêu Ai Cập
    n1 = _noise_grid(S, S, 48, 2101)
    n2 = _noise_grid(S, S, 12, 2102)
    n3 = _noise_grid(S, S, 4, 2103)
    sarr = np.zeros((S, S, 3), dtype=np.float32)
    sarr[..., 0] = 0.76 + (n1 - 0.5) * 0.14 + (n2 - 0.5) * 0.06 + (n3 - 0.5) * 0.03
    sarr[..., 1] = 0.60 + (n1 - 0.5) * 0.11 + (n2 - 0.5) * 0.05 + (n3 - 0.5) * 0.025
    sarr[..., 2] = 0.40 + (n1 - 0.5) * 0.08 + (n2 - 0.5) * 0.04 + (n3 - 0.5) * 0.02
    stone_img = Image.fromarray(np.clip(sarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(stone_img, "RGBA")

    # Rãnh khối đá xây ngang + mạch đứng so le
    row_h = 64
    for row_idx, y_l in enumerate(range(0, S, row_h)):
        sd.line([(0, y_l), (S, y_l)], fill=(72, 50, 26, 185), width=3)
        sd.line([(0, y_l + 4), (S, y_l + 4)], fill=(242, 212, 162, 110), width=2)
        offset = 64 if (row_idx % 2 == 1) else 0
        for x_l in range(offset, S, 128):
            sd.line([(x_l, y_l), (x_l, y_l + row_h)], fill=(78, 54, 28, 150), width=2)
            sd.line([(x_l + 3, y_l + 3), (x_l + 3, y_l + row_h - 2)], fill=(238, 206, 154, 80), width=1)

    # 2 dải phù điêu Ai Cập (chevrons + thoi / ankh cách điệu)
    for fy in (160, 352):
        sd.rectangle([0, fy - 24, S, fy + 24], fill=(168, 126, 76, 85))
        sd.line([(0, fy - 24), (S, fy - 24)], fill=(68, 46, 22, 190), width=3)
        sd.line([(0, fy + 24), (S, fy + 24)], fill=(68, 46, 22, 190), width=3)
        for rx in range(0, S, 32):
            # Họa tiết chevron
            sd.line([(rx, fy + 16), (rx + 16, fy - 16), (rx + 32, fy + 16)], fill=(88, 60, 30, 165), width=3)
            sd.line([(rx, fy + 19), (rx + 16, fy - 13), (rx + 32, fy + 19)], fill=(238, 204, 148, 95), width=2)
        for rx in range(32, S, 64):
            # Hình thoi + vòng ankh nhỏ ở tâm
            sd.polygon([(rx, fy - 14), (rx + 10, fy), (rx, fy + 14), (rx - 10, fy)], outline=(230, 190, 118, 160), width=2)
            sd.ellipse([rx - 4, fy - 4, rx + 4, fy + 4], outline=(76, 52, 24, 175), width=2)

    stone_p = os.path.join(OUT_DIR, "tex_sword_seal_stone.png")
    stone_img.save(stone_p)

    # 2. tex_sword_seal_cloth.png: Vỏ dây leo gai khô sa mạc (gỗ nâu sẫm vặn xoắn, vết nứt khô & xơ vỏ bạc nắng)
    n4 = _noise_grid(S, S, 16, 2121)
    n5 = _noise_grid(S, S, 4, 2122)
    carr = np.zeros((S, S, 3), dtype=np.float32)
    carr[..., 0] = 0.36 + (n4 - 0.5) * 0.14 + (n5 - 0.5) * 0.08
    carr[..., 1] = 0.25 + (n4 - 0.5) * 0.10 + (n5 - 0.5) * 0.06
    carr[..., 2] = 0.15 + (n4 - 0.5) * 0.06 + (n5 - 0.5) * 0.04
    cloth_img = Image.fromarray(np.clip(carr * 255, 0, 255).astype(np.uint8), mode="RGB")
    cd = ImageDraw.Draw(cloth_img, "RGBA")

    # Sớ vỏ gỗ xoắn dọc + rãnh nứt sẫm + gân vỏ bạc nắng
    rng_b = np.random.default_rng(2129)
    for k in range(0, S, 10):
        xo = int(rng_b.integers(-4, 5))
        cd.line([(k, 0), (k + xo, S // 2), (k, S)], fill=(42, 26, 15, 130), width=2)
        if k % 20 == 0:
            cd.line([(k + 3, 0), (k + xo + 3, S // 2), (k + 3, S)], fill=(154, 122, 86, 85), width=2)
    for _ in range(48):
        cx0 = int(rng_b.integers(0, S))
        cy0 = int(rng_b.integers(0, S))
        ln = int(rng_b.integers(24, 96))
        cd.line([(cx0, cy0), (cx0 + int(rng_b.integers(-8, 9)), cy0 + ln)], fill=(28, 16, 8, 155), width=2)

    cloth_p = os.path.join(OUT_DIR, "tex_sword_seal_cloth.png")
    cloth_img.save(cloth_p)

    # 3. tex_sword_seal_metal.png: Đồng cổ vàng rèn búa + patina tối ở khe rãnh
    gn1 = _noise_grid(S, S, 24, 2141)
    gn2 = _noise_grid(S, S, 6, 2142)
    marr = np.zeros((S, S, 3), dtype=np.float32)
    marr[..., 0] = 0.84 + (gn1 - 0.5) * 0.14 + (gn2 - 0.5) * 0.07
    marr[..., 1] = 0.65 + (gn1 - 0.5) * 0.12 + (gn2 - 0.5) * 0.06
    marr[..., 2] = 0.24 + (gn1 - 0.5) * 0.08 + (gn2 - 0.5) * 0.04
    metal_img = Image.fromarray(np.clip(marr * 255, 0, 255).astype(np.uint8), mode="RGB")
    md = ImageDraw.Draw(metal_img, "RGBA")
    for y_s in range(0, S, 16):
        md.line([(0, y_s), (S, y_s)], fill=(255, 232, 160, 42), width=2)
        md.line([(0, y_s + 8), (S, y_s + 8)], fill=(96, 68, 20, 45), width=2)
    metal_p = os.path.join(OUT_DIR, "tex_sword_seal_metal.png")
    metal_img.save(metal_p)

    return stone_p, cloth_p, metal_p


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_sword_seal_stone.png"),
        os.path.join(OUT_DIR, "tex_sword_seal_cloth.png"),
        os.path.join(OUT_DIR, "tex_sword_seal_metal.png"),
    )


def make_mat(name, img_path=None, roughness=0.85, metallic=0.0, tint=(1.0, 1.0, 1.0, 1.0), emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if img_path is not None:
        tx = nt.nodes.new("ShaderNodeTexImage")
        tx.image = bpy.data.images.load(img_path)
        tx.image.pack()
        nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
        nt.nodes.active = tx
    else:
        bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emission_strength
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


def add_poly_prism(bm, tiers, segments=8, mat_idx=0, rot_z=0.0, center_xy=(0.0, 0.0)):
    cx, cy = center_xy
    rings = []
    for z, r in tiers:
        ring = []
        for i in range(segments):
            ang = rot_z + 2.0 * math.pi * i / segments
            ring.append(bm.verts.new(Vector((cx + math.cos(ang) * r, cy + math.sin(ang) * r, z))))
        rings.append(ring)
    faces = [bm.faces.new(list(reversed(rings[0]))), bm.faces.new(rings[-1])]
    for ri in range(len(rings) - 1):
        a, b = rings[ri], rings[ri + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            faces.append(bm.faces.new([a[i], a[ni], b[ni], b[i]]))
    for f in faces:
        f.material_index = mat_idx


def add_band_ring(bm, z_center, height, r_in, r_out, segments=12, mat_idx=0, rot_euler=(0.0, 0.0, 0.0), rot_z_grid=0.0):
    """Tạo vòng đai rỗng kín mặt phẳng khép kín (hugs pillar shaft cleanly)."""
    xf = (
        Matrix.Translation((0.0, 0.0, z_center))
        @ Matrix.Rotation(rot_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_euler[0], 4, "X")
    )
    hz = height * 0.5
    in_bot, in_top, out_bot, out_top = [], [], [], []
    for i in range(segments):
        ang = rot_z_grid + 2.0 * math.pi * i / segments
        c, s = math.cos(ang), math.sin(ang)
        in_bot.append(bm.verts.new(xf @ Vector((c * r_in, s * r_in, -hz))))
        in_top.append(bm.verts.new(xf @ Vector((c * r_in, s * r_in, hz))))
        out_bot.append(bm.verts.new(xf @ Vector((c * r_out, s * r_out, -hz))))
        out_top.append(bm.verts.new(xf @ Vector((c * r_out, s * r_out, hz))))
    faces = []
    for i in range(segments):
        ni = (i + 1) % segments
        faces.append(bm.faces.new([out_bot[i], out_bot[ni], out_top[ni], out_top[i]]))  # Mặt ngoài
        faces.append(bm.faces.new([in_top[i], in_top[ni], in_bot[ni], in_bot[i]]))    # Mặt trong
        faces.append(bm.faces.new([in_top[i], out_top[i], out_top[ni], in_top[ni]]))  # Mặt trên
        faces.append(bm.faces.new([in_bot[i], in_bot[ni], out_bot[ni], out_bot[i]]))  # Mặt dưới
    for f in faces:
        f.material_index = mat_idx


def add_ring_tube(bm, center, major_r, minor_r, major_segs=20, minor_segs=6, mat_idx=0, rot_euler=(0.0, 0.0, 0.0)):
    """Vòng tròn cắt đa giác cho vòng astrolabe kim loại."""
    xf = (
        Matrix.Translation(center)
        @ Matrix.Rotation(rot_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_euler[0], 4, "X")
    )
    loops = []
    for i in range(major_segs):
        theta = 2.0 * math.pi * i / major_segs
        ct, st = math.cos(theta), math.sin(theta)
        ring = []
        for j in range(minor_segs):
            phi = 2.0 * math.pi * j / minor_segs
            cp, sp = math.cos(phi), math.sin(phi)
            rr = major_r + cp * minor_r
            pt = Vector((ct * rr, st * rr, sp * minor_r))
            ring.append(bm.verts.new(xf @ pt))
        loops.append(ring)
    for i in range(major_segs):
        ni = (i + 1) % major_segs
        a, b = loops[i], loops[ni]
        for j in range(minor_segs):
            nj = (j + 1) % minor_segs
            f = bm.faces.new([a[j], b[j], b[nj], a[nj]])
            f.material_index = mat_idx


def add_ribbon_strip(bm, slices, mat_cloth=0, mat_metal=1, base_angle=0.0):
    """
    slices: list of (z, radial_r, half_width, thickness, tangent_sway)
    Tạo dải vải lượn sóng S-wave có đầu chốt kim loại nhọn đuôi én ở cuối.
    """
    ca, sa = math.cos(base_angle), math.sin(base_angle)
    n_vec = Vector((ca, sa, 0.0))      # Hướng xuyên tâm ra ngoài
    t_vec = Vector((-sa, ca, 0.0))     # Hướng tiếp tuyến ngang dải vải

    # Tạo 3 phần: phần vải (slices[0:-1]) và mũi chốt kim loại (từ áp cuối tới cuối + mũi nhọn)
    rings = []
    for idx, (z, r, hw, thk, sway) in enumerate(slices):
        c = n_vec * r + t_vec * sway + Vector((0.0, 0.0, z))
        v0 = bm.verts.new(c - t_vec * hw - n_vec * (thk * 0.5))
        v1 = bm.verts.new(c + t_vec * hw - n_vec * (thk * 0.5))
        v2 = bm.verts.new(c + t_vec * hw + n_vec * (thk * 0.5))
        v3 = bm.verts.new(c - t_vec * hw + n_vec * (thk * 0.5))
        rings.append((v0, v1, v2, v3))

    # Đóng nắp trên
    f_top = bm.faces.new([rings[0][3], rings[0][2], rings[0][1], rings[0][0]])
    f_top.material_index = mat_cloth

    last_cloth_idx = max(1, len(rings) - 2)
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        m = mat_cloth if i < last_cloth_idx else mat_metal
        for k in range(4):
            nk = (k + 1) % 4
            f = bm.faces.new([a[k], a[nk], b[nk], b[k]])
            f.material_index = m

    # Đuôi én tách đôi ở đáy dải vải
    z_e, r_e, hw_e, thk_e, sway_e = slices[-1]
    c_e = n_vec * r_e + t_vec * sway_e + Vector((0.0, 0.0, z_e))
    # Đỉnh lõm chữ V ở giữa
    v_notch_in = bm.verts.new(c_e + Vector((0.0, 0.0, -0.02)) - n_vec * (thk_e * 0.45))
    v_notch_out = bm.verts.new(c_e + Vector((0.0, 0.0, -0.02)) + n_vec * (thk_e * 0.45))
    # Hai mũi nhọn trái & phải
    v_tip_l = bm.verts.new(c_e - t_vec * (hw_e * 0.85) + Vector((0.0, 0.0, -0.14)))
    v_tip_r = bm.verts.new(c_e + t_vec * (hw_e * 0.85) + Vector((0.0, 0.0, -0.14)))
    b_l, b_r, f_r, f_l = rings[-1]
    for tri in [
        [b_l, v_notch_in, v_tip_l],
        [f_l, v_tip_l, v_notch_out],
        [b_l, v_tip_l, f_l],
        [v_tip_l, v_notch_in, v_notch_out],
        [v_notch_in, b_r, v_tip_r],
        [v_notch_out, v_tip_r, f_r],
        [b_r, f_r, v_tip_r],
        [v_notch_in, v_tip_r, v_notch_out],
    ]:
        f = bm.faces.new(tri)
        f.material_index = mat_metal


def add_faceted_gem(bm, center, rx, ry, rz, mat_idx=0, rot_euler=(0.0, 0.0, 0.0)):
    """Đa diện kim cương sắc cạnh."""
    xf = (
        Matrix.Translation(center)
        @ Matrix.Rotation(rot_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_euler[0], 4, "X")
    )
    vt = bm.verts.new(xf @ Vector((0.0, 0.0, rz)))
    vb = bm.verts.new(xf @ Vector((0.0, 0.0, -rz)))
    ring = [
        bm.verts.new(xf @ Vector((rx, 0.0, 0.0))),
        bm.verts.new(xf @ Vector((0.0, ry, 0.0))),
        bm.verts.new(xf @ Vector((-rx, 0.0, 0.0))),
        bm.verts.new(xf @ Vector((0.0, -ry, 0.0))),
    ]
    for i in range(4):
        ni = (i + 1) % 4
        f1 = bm.faces.new([ring[i], ring[ni], vt])
        f1.material_index = mat_idx
        f2 = bm.faces.new([ring[ni], ring[i], vb])
        f2.material_index = mat_idx


def box_uv(bm, scale=0.65):
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            c = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv].uv = (c.x * scale, c.y * scale)
            elif ax >= ay and ax >= az:
                loop[uv].uv = (c.y * scale, c.z * scale)
            else:
                loop[uv].uv = (c.x * scale, c.z * scale)


def create_obj(name, bm, mats, col):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    for p in obj.data.polygons:
        p.use_smooth = False
    return obj


def build_base_bm():
    """Slot 0: Stone, 1: DarkStone, 2: Bronze, 3: RuneGlow."""
    STONE, DARK, BRONZE, RUNE = 0, 1, 2, 3
    bm = bmesh.new()

    # 1. Bệ tam cấp bát giác 3 tầng (r = 0.92 -> 0.64m, z = 0.00..0.58m)
    add_poly_prism(bm, [(0.00, 0.92), (0.18, 0.88)], segments=8, mat_idx=DARK, rot_z=math.pi / 8.0)
    add_poly_prism(bm, [(0.18, 0.80), (0.36, 0.76)], segments=8, mat_idx=STONE, rot_z=math.pi / 8.0)
    add_poly_prism(bm, [(0.36, 0.68), (0.44, 0.66)], segments=8, mat_idx=DARK, rot_z=math.pi / 8.0)
    # Dải cổ ngữ ngọc xanh chìm & viền đồng trên bệ
    add_poly_prism(bm, [(0.44, 0.61), (0.50, 0.61)], segments=8, mat_idx=RUNE, rot_z=math.pi / 8.0)
    add_poly_prism(bm, [(0.50, 0.65), (0.58, 0.61)], segments=8, mat_idx=BRONZE, rot_z=math.pi / 8.0)

    # 4 chân chống vát góc chéo (diagonal buttresses) neo trụ vào bệ
    for i in range(4):
        ang = math.pi * 0.25 + i * math.pi * 0.5
        bx, by = math.cos(ang) * 0.56, math.sin(ang) * 0.56
        add_box(bm, (bx, by, 0.50), (0.20, 0.34, 0.42), mat_idx=DARK, rot_euler=(-0.38, 0.0, ang + math.pi * 0.5), bevel=0.02)
        cx, cy = math.cos(ang) * 0.68, math.sin(ang) * 0.68
        add_box(bm, (cx, cy, 0.30), (0.14, 0.14, 0.12), mat_idx=BRONZE, rot_euler=(0.0, 0.0, ang), bevel=0.015)

    # 2. Thân trụ xẻ rãnh (fluted shaft): lõi 8 cạnh tối + 4 trụ góc vát nổi bật + đai kẹp đồng
    add_poly_prism(bm, [(0.58, 0.45), (2.22, 0.37)], segments=8, mat_idx=DARK, rot_z=math.pi / 8.0)
    for i in range(4):
        ang = math.pi * 0.25 + i * math.pi * 0.5
        px, py = math.cos(ang) * 0.36, math.sin(ang) * 0.36
        # Trụ góc sa thạch dựng dọc slightly tapered look via stepped segments
        add_box(bm, (px, py, 1.40), (0.22, 0.22, 1.62), mat_idx=STONE, rot_euler=(0.0, 0.0, ang), bevel=0.025)
        # Vòng ngàm đồng ôm trụ góc ở chân & đỉnh thân trụ
        kx, ky = math.cos(ang) * 0.38, math.sin(ang) * 0.38
        add_box(bm, (kx, ky, 0.72), (0.25, 0.25, 0.09), mat_idx=BRONZE, rot_euler=(0.0, 0.0, ang), bevel=0.015)
        add_box(bm, (kx, ky, 2.08), (0.25, 0.25, 0.09), mat_idx=BRONZE, rot_euler=(0.0, 0.0, ang), bevel=0.015)

    # 3. Biểu tượng Thanh Kiếm đồng + rãnh phát sáng ngọc ở CẢ 4 MẶT chính (±X, ±Y) -> nhìn từ góc nào cũng thấy rõ dùng KIẾM!
    for i in range(4):
        ang = i * math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        rot_face = (0.0, 0.0, ang)
        # Rãnh cổ ngữ ngọc phát sáng chạy dọc sau thanh kiếm
        rx, ry = ca * 0.415, sa * 0.415
        add_box(bm, (rx, ry, 1.38), (0.04, 0.14, 1.44), mat_idx=RUNE, rot_euler=rot_face)
        # Sống & lưỡi kiếm đồng dập nổi rõ rệt
        sx, sy = ca * 0.445, sa * 0.445
        add_box(bm, (sx, sy, 1.36), (0.06, 0.09, 1.38), mat_idx=BRONZE, rot_euler=rot_face, bevel=0.015)
        # Mũi kiếm vát nhọn chĩa xuống dưới chân trụ (z = 0.64..0.76)
        add_faceted_gem(bm, (sx, sy, 0.66), 0.04, 0.055, 0.11, mat_idx=BRONZE, rot_euler=rot_face)
        # Lá chắn ngang có cánh cong vểnh ở z = 1.98
        gx, gy = ca * 0.455, sa * 0.455
        add_box(bm, (gx, gy, 1.98), (0.08, 0.46, 0.085), mat_idx=BRONZE, rot_euler=rot_face, bevel=0.018)
        # 2 đầu cánh lá chắn chĩa lên
        tx_vec, ty_vec = -sa, ca
        for side in (-1.0, 1.0):
            wx = gx + tx_vec * (side * 0.22)
            wy = gy + ty_vec * (side * 0.22)
            add_box(bm, (wx, wy, 2.04), (0.075, 0.09, 0.10), mat_idx=BRONZE, rot_euler=(side * 0.42, 0.0, ang), bevel=0.012)
        # Đốc kiếm & chuôi ngọc thoi ở z = 2.20
        add_faceted_gem(bm, (gx, gy, 2.22), 0.055, 0.085, 0.085, mat_idx=BRONZE, rot_euler=rot_face)

    # 4. Vương miện Ai Cập loe trên đỉnh (cavetto cornice z = 2.22..2.52m) + chén đồng & 4 cánh sen đỡ ngọc
    add_poly_prism(bm, [(2.20, 0.46), (2.28, 0.48)], segments=8, mat_idx=BRONZE, rot_z=math.pi / 8.0)
    add_poly_prism(bm, [(2.28, 0.44), (2.40, 0.52), (2.52, 0.63)], segments=8, mat_idx=STONE, rot_z=math.pi / 8.0)
    add_poly_prism(bm, [(2.52, 0.64), (2.60, 0.60)], segments=8, mat_idx=BRONZE, rot_z=math.pi / 8.0)
    add_poly_prism(bm, [(2.58, 0.44), (2.66, 0.40)], segments=8, mat_idx=DARK, rot_z=math.pi / 8.0)
    # Rãnh ngọc xanh nhỏ quanh cổ đỉnh trụ
    add_poly_prism(bm, [(2.24, 0.475), (2.265, 0.475)], segments=8, mat_idx=RUNE, rot_z=math.pi / 8.0)

    # 4 ngàm chấu hoa sen uốn cong 3 đốt ôm lấy không gian quanh tinh thể (z = 2.54..2.94m)
    for i in range(4):
        ang = math.pi * 0.25 + i * math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        # Đốt 1: xòe ra ngoài
        add_box(bm, (ca * 0.47, sa * 0.47, 2.66), (0.11, 0.14, 0.24), mat_idx=BRONZE, rot_euler=(0.0, 0.42, ang), bevel=0.015)
        # Đốt 2: vươn thẳng lên cao
        add_box(bm, (ca * 0.51, sa * 0.51, 2.83), (0.095, 0.12, 0.20), mat_idx=BRONZE, rot_euler=(0.0, 0.08, ang), bevel=0.015)
        # Đốt 3: khum nhọn hướng vào viên ngọc
        add_box(bm, (ca * 0.44, sa * 0.44, 2.96), (0.075, 0.09, 0.17), mat_idx=BRONZE, rot_euler=(0.0, -0.52, ang), bevel=0.012)

    box_uv(bm, scale=0.62)
    return bm


def add_vine_tube(bm, points, radii, segs=6, mat_idx=0):
    """Tạo đoạn dây leo gỗ sần sùi 6 cạnh chạy dọc danh sách điểm 3D, có đầu bịt kín."""
    n = len(points)
    if n < 2:
        return
    vecs = [Vector(p) for p in points]
    rings = []
    tangents = []
    u_prev = None
    for i in range(n):
        if i == 0:
            t = vecs[1] - vecs[0]
        elif i == n - 1:
            t = vecs[-1] - vecs[-2]
        else:
            t = vecs[i + 1] - vecs[i - 1]
        if t.length_squared < 1e-8:
            t = Vector((0.0, 0.0, 1.0))
        else:
            t.normalize()
        tangents.append(t)

        if u_prev is None:
            ref = Vector((0.0, 0.0, 1.0)) if abs(t.z) < 0.88 else Vector((1.0, 0.0, 0.0))
            u = t.cross(ref).normalized()
        else:
            u = u_prev - t * u_prev.dot(t)
            if u.length_squared < 1e-6:
                ref = Vector((0.0, 0.0, 1.0)) if abs(t.z) < 0.88 else Vector((1.0, 0.0, 0.0))
                u = t.cross(ref).normalized()
            else:
                u.normalize()
        v = t.cross(u).normalized()
        u_prev = u

        r = float(radii[i])
        ring = []
        twist = i * 0.22
        for j in range(segs):
            ang = twist + 2.0 * math.pi * j / segs
            ridge = 1.0 + (0.14 if (j % 2 == 0) else -0.08)
            pt = vecs[i] + (u * math.cos(ang) + v * math.sin(ang)) * (r * ridge)
            ring.append(bm.verts.new(pt))
        rings.append(ring)

    for i in range(n - 1):
        a, b = rings[i], rings[i + 1]
        for j in range(segs):
            nj = (j + 1) % segs
            f = bm.faces.new([a[j], a[nj], b[nj], b[j]])
            f.material_index = mat_idx

    tip0 = bm.verts.new(vecs[0] - tangents[0] * max(0.02, float(radii[0]) * 0.85))
    tip1 = bm.verts.new(vecs[-1] + tangents[-1] * max(0.02, float(radii[-1]) * 1.15))
    for j in range(segs):
        nj = (j + 1) % segs
        f0 = bm.faces.new([rings[0][nj], rings[0][j], tip0])
        f0.material_index = mat_idx
        f1 = bm.faces.new([rings[-1][j], rings[-1][nj], tip1])
        f1.material_index = mat_idx


def add_thorn(bm, base_pt, dir_vec, length=0.16, base_r=0.032, mat_idx=1):
    """Tạo gai nhọn 4 cạnh đâm xiên ra khỏi thân dây leo."""
    bp = Vector(base_pt)
    d = Vector(dir_vec)
    if d.length_squared < 1e-8:
        return
    d.normalize()
    ref = Vector((0.0, 0.0, 1.0)) if abs(d.z) < 0.88 else Vector((1.0, 0.0, 0.0))
    u = d.cross(ref).normalized()
    v = d.cross(u).normalized()
    root_c = bp - d * (base_r * 0.45)
    ring = [
        bm.verts.new(root_c + u * base_r),
        bm.verts.new(root_c + v * base_r),
        bm.verts.new(root_c - u * base_r),
        bm.verts.new(root_c - v * base_r),
    ]
    tip = bm.verts.new(bp + d * length)
    f_base = bm.faces.new(list(reversed(ring)))
    f_base.material_index = mat_idx
    for j in range(4):
        nj = (j + 1) % 4
        f = bm.faces.new([ring[j], ring[nj], tip])
        f.material_index = mat_idx


def build_wraps_bm():
    """Slot 0: VineBark (dây leo gỗ khô chằng chịt), 1: Thorn (gai nhọn khô bạc nắng). Chém bằng Kiếm để cắt đứt!"""
    VINE, THORN = 0, 1
    bm = bmesh.new()

    def _add_spiral_vine(start_ang, turns, z0, z1, r0, r1, rad0, rad1, steps=22, wave_seed=0.0, thorn_every=3):
        pts = []
        rads = []
        for s in range(steps + 1):
            t = float(s) / float(steps)
            ang = start_ang + turns * 2.0 * math.pi * t
            z = z0 + (z1 - z0) * t + math.sin(t * 7.0 + wave_seed) * 0.045
            # Giữa thân hơi thu nhẹ ôm sát trụ, chân bện loe ra mặt đất
            base_flare = (1.0 - min(1.0, t / 0.20)) ** 2 * 0.36
            r = r0 + (r1 - r0) * t + base_flare + math.sin(t * 11.0 + wave_seed) * 0.025
            pts.append((math.cos(ang) * r, math.sin(ang) * r, z))
            rads.append(rad0 + (rad1 - rad0) * t)
        add_vine_tube(bm, pts, rads, segs=6, mat_idx=VINE)

        for s in range(2, steps - 1, thorn_every):
            p = Vector(pts[s])
            out_dir = Vector((p.x, p.y, 0.0)).normalized()
            up_bias = 0.35 if (s % 2 == 0) else -0.18
            side = Vector((-out_dir.y, out_dir.x, 0.0)) * (0.28 if (s % 2 == 0) else -0.28)
            d = (out_dir + side + Vector((0.0, 0.0, up_bias))).normalized()
            add_thorn(bm, p + d * (rads[s] * 0.55), d, length=0.14 + 0.05 * ((s + int(wave_seed)) % 3), base_r=0.028, mat_idx=THORN)

    # 1. 3 rễ/dây gai lớn xoắn từ nền đất trùm kín thân trụ lên tới vương miện
    _add_spiral_vine(start_ang=0.25, turns=1.65, z0=0.06, z1=2.48, r0=0.60, r1=0.52, rad0=0.072, rad1=0.036, steps=24, wave_seed=1.0, thorn_every=2)
    _add_spiral_vine(start_ang=2.35, turns=1.55, z0=0.06, z1=2.55, r0=0.59, r1=0.53, rad0=0.068, rad1=0.034, steps=24, wave_seed=3.2, thorn_every=2)
    _add_spiral_vine(start_ang=4.40, turns=-1.45, z0=0.08, z1=2.42, r0=0.58, r1=0.54, rad0=0.066, rad1=0.034, steps=24, wave_seed=5.1, thorn_every=3)

    # 2. 2 dây chéo thắt chặt ngang thân (cản biểu tượng Kiếm) để người chơi nhìn là thấy phải chém đứt
    _add_spiral_vine(start_ang=1.10, turns=0.95, z0=1.02, z1=1.88, r0=0.55, r1=0.54, rad0=0.056, rad1=0.044, steps=16, wave_seed=2.4, thorn_every=2)
    _add_spiral_vine(start_ang=3.80, turns=-0.95, z0=1.06, z1=1.92, r0=0.55, r1=0.54, rad0=0.054, rad1=0.042, steps=16, wave_seed=4.7, thorn_every=2)

    # 3. 4 vòi gai uốn vòm lên chụp lấy tinh thể ngọc trên đỉnh (giam hãm cơ quan không cho phát sáng)
    for i in range(4):
        ang0 = math.pi * 0.25 + i * math.pi * 0.5
        cage_pts = []
        cage_rads = []
        for s in range(9):
            t = float(s) / 8.0
            a = ang0 + t * 0.72 * (1.0 if i % 2 == 0 else -1.0)
            r = 0.62 - 0.30 * (t ** 1.35) + math.sin(t * math.pi) * 0.08
            z = 2.40 + t * 1.02
            cage_pts.append((math.cos(a) * r, math.sin(a) * r, z))
            cage_rads.append(0.046 * (1.0 - 0.45 * t))
        add_vine_tube(bm, cage_pts, cage_rads, segs=6, mat_idx=VINE)
        for idx_t in (3, 5, 7):
            p = Vector(cage_pts[idx_t])
            out_d = (Vector((p.x, p.y, 0.15))).normalized()
            add_thorn(bm, p, out_d, length=0.17, base_r=0.025, mat_idx=THORN)

    # 4. 8 nhánh gai phụ chìa ra tua tủa 4 phía giúp silhouette dễ nhận ra ngay từ xa
    for i in range(8):
        ang = i * (math.pi * 0.25) + 0.18
        ca, sa = math.cos(ang), math.sin(ang)
        z_b = 0.86 + (i % 4) * 0.42
        r_b = 0.52
        twig_pts = [
            (ca * r_b, sa * r_b, z_b),
            (ca * (r_b + 0.20), sa * (r_b + 0.20), z_b + 0.06),
            (ca * (r_b + 0.34), sa * (r_b + 0.34), z_b + (0.14 if i % 2 == 0 else -0.05)),
        ]
        add_vine_tube(bm, twig_pts, [0.038, 0.026, 0.014], segs=5, mat_idx=VINE)
        p_mid = Vector(twig_pts[1])
        side_d = Vector((-sa * 0.6 + ca * 0.7, ca * 0.6 + sa * 0.7, 0.35)).normalized()
        add_thorn(bm, p_mid, side_d, length=0.14, base_r=0.024, mat_idx=THORN)

    box_uv(bm, scale=0.95)
    return bm


def build_crystal_bm():
    """Tinh thể ngọc Lưỡi Kiếm 8 cạnh (z = 2.66..3.54m) + 2 vòng astrolabe vàng giao nhau."""
    CORE, BRONZE = 0, 1
    bm = bmesh.new()

    # Tinh thể lưỡi kiếm 8 cạnh vót 2 đầu
    add_poly_prism(
        bm,
        [(2.66, 0.015), (2.88, 0.21), (3.08, 0.25), (3.24, 0.19), (3.54, 0.012)],
        segments=8,
        mat_idx=CORE,
        rot_z=math.pi / 8.0,
    )

    # 2 vòng astrolabe vàng đồng lồng nhau quay nghiêng quanh tâm tinh thể (z = 3.06m)
    add_ring_tube(bm, (0.0, 0.0, 3.06), major_r=0.34, minor_r=0.026, major_segs=20, minor_segs=6, mat_idx=BRONZE, rot_euler=(0.45, 0.12, 0.0))
    add_ring_tube(bm, (0.0, 0.0, 3.06), major_r=0.42, minor_r=0.028, major_segs=24, minor_segs=6, mat_idx=BRONZE, rot_euler=(-0.35, -0.45, 0.25))

    # 4 điểm dấu thoi vàng nhỏ xung quanh vòng ngoài
    for i in range(4):
        ang = i * math.pi * 0.5
        px, py = math.cos(ang) * 0.42, math.sin(ang) * 0.42
        pz = 3.06 + math.sin(ang) * 0.14
        add_faceted_gem(bm, (px, py, pz), 0.055, 0.055, 0.075, mat_idx=BRONZE)

    box_uv(bm, scale=1.0)
    return bm


def build_sword_seal():
    stone_p, cloth_p, metal_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_seal_stone", stone_p, roughness=0.86, metallic=0.0, tint=(0.82, 0.66, 0.46, 1.0))
    mat_dark = make_mat("mat_seal_stone_dark", stone_p, roughness=0.90, metallic=0.0, tint=(0.56, 0.42, 0.28, 1.0))
    mat_bronze = make_mat("mat_seal_bronze", metal_p, roughness=0.34, metallic=0.78, tint=(0.90, 0.72, 0.30, 1.0))
    mat_cloth = make_mat("mat_seal_cloth", cloth_p, roughness=0.92, metallic=0.0, tint=(0.50, 0.34, 0.21, 1.0))
    mat_core = make_mat(
        "mat_seal_core",
        img_path=None,
        roughness=0.16,
        metallic=0.10,
        tint=(0.24, 0.94, 0.80, 1.0),
        emission=(0.18, 0.96, 0.82, 1.0),
        emission_strength=2.0,
    )
    mat_thorn = make_mat(
        "mat_seal_thorn",
        img_path=None,
        roughness=0.84,
        metallic=0.0,
        tint=(0.78, 0.66, 0.46, 1.0),
    )
    mat_rune = make_mat(
        "mat_seal_rune",
        img_path=None,
        roughness=0.25,
        metallic=0.05,
        tint=(0.20, 0.88, 0.80, 1.0),
        emission=(0.16, 0.92, 0.82, 1.0),
        emission_strength=1.2,
    )

    create_obj("SealPillarBase", build_base_bm(), [mat_stone, mat_dark, mat_bronze, mat_rune], col)
    create_obj("SealWraps", build_wraps_bm(), [mat_cloth, mat_thorn], col)
    create_obj("SealCoreCrystal", build_crystal_bm(), [mat_core, mat_bronze], col)

    blend_path = os.path.join(OUT_DIR, "desert_sword_seal.blend")
    glb_path = os.path.join(OUT_DIR, "desert_sword_seal.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
    )
    print(f"DONE desert_sword_seal (3 objects) -> {glb_path}")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build_sword_seal()
