"""
Tạo asset 3D: Cửa Đá Phong Ấn Đôi Lối Vào Kim Tự Tháp (Pyramid Sealed Door)
Thư mục nguồn: assets/models/desert/pyramid_sealed_door/
Đầu ra:
  - tex_door_sandstone.png (512x512 đá sa thạch đền cổ chạm khắc)
  - tex_door_bronze.png    (512x512 đồng cổ Ai Cập rèn tay)
  - tex_door_rune_off.png  (512x512 ngọc & cổ ngữ trạng thái tối/khóa)
  - tex_door_rune_lit.png  (512x512 ngọc & cổ ngữ trạng thái bùng sáng vàng cam - dùng khi Quiz giải xong)
  - pyramid_sealed_door.blend
  - pyramid_sealed_door.glb
Tách sẵn 6 mesh object cho animation & highlight trong Godot:
  1. DoorLeaf_Left   (x > 0 -> phía Bắc / trái trên front.png)
  2. DoorLeaf_Right  (x < 0 -> phía Nam / phải trên front.png)
  3. LockGem_Left    (material riêng: mat_lock_rune_left)
  4. LockGem_Right   (material riêng: mat_lock_rune_right)
  5. CenterSeal      (huy hiệu Đĩa Mặt Trời / Scarab ở tâm cửa)
  6. SealChains      (4 dây xích đồng mắt xích thật chằng hình X từ 4 góc vào CenterSeal)
Quy ước: min_z = 0.0 (Godot min_y = 0.0), mặt trước trang trí hướng +Y (Godot -Z).
Kích thước mục tiêu: rộng 7.80m (X) × dày ~1.20m (Y Blender / Z Godot) × cao 7.30m (Z Blender / Y Godot).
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

    # 1. tex_door_sandstone.png: Đá sa thạch đền cổ khớp với Kim Tự Tháp
    n1 = _noise_grid(S, S, 32, 801)
    n2 = _noise_grid(S, S, 8, 802)
    n3 = _noise_grid(S, S, 4, 803)
    sarr = np.zeros((S, S, 3), dtype=np.float32)
    sarr[..., 0] = 0.80 + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.06
    sarr[..., 1] = 0.62 + (n1 - 0.5) * 0.10 + (n2 - 0.5) * 0.05
    sarr[..., 2] = 0.39 + (n1 - 0.5) * 0.08 + (n3 - 0.5) * 0.04
    simg = Image.fromarray(np.clip(sarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(simg, "RGBA")

    rows = [0, 128, 256, 384, 512]
    offsets = [0, 86, 40, 140]
    for ri in range(len(rows) - 1):
        y0, y1 = rows[ri], rows[ri + 1]
        step_x = 170 if ri % 2 == 0 else 190
        for x0 in range(-offsets[ri], S + step_x, step_x):
            bx0, bx1 = x0, x0 + step_x
            shade = ((ri * 31 + x0 * 17) % 24) - 12
            tint = (
                max(0, min(255, 200 + shade)),
                max(0, min(255, 154 + shade)),
                max(0, min(255, 98 + shade // 2)),
                48,
            )
            sd.rectangle([bx0 + 6, y0 + 6, bx1 - 6, y1 - 6], fill=tint)
            sd.line([(bx0 + 5, y0 + 5), (bx1 - 6, y0 + 5)], fill=(248, 218, 165, 175), width=4)
            sd.line([(bx0 + 5, y0 + 5), (bx0 + 5, y1 - 6)], fill=(238, 204, 148, 130), width=3)
            sd.line([(bx0 + 5, y1 - 5), (bx1 - 5, y1 - 5)], fill=(96, 62, 34, 165), width=4)
            sd.line([(bx1 - 5, y0 + 5), (bx1 - 5, y1 - 5)], fill=(110, 72, 40, 120), width=3)
            sd.rectangle([bx0, y0, bx1, y0 + 3], fill=(78, 50, 28, 210))
            sd.rectangle([bx0, y0, bx0 + 3, y1], fill=(78, 50, 28, 210))

    # Khắc vài khối chữ tượng hình chìm rời rạc nhẹ thay vì băng lặp cắt ngang cửa
    for bx, by in ((110, 145), (310, 275), (90, 415), (360, 415)):
        sd.rectangle([bx, by, bx + 48, by + 26], outline=(98, 64, 30, 120), width=2)
        sd.line([(bx + 24, by + 4), (bx + 24, by + 22)], fill=(235, 196, 122, 90), width=2)

    for pts in (
        [(55, 44), (76, 80), (68, 114)],
        [(334, 140), (352, 176), (344, 218)],
        [(188, 304), (208, 344), (196, 376)],
        [(430, 392), (412, 434), (426, 472)],
    ):
        sd.line(pts, fill=(74, 46, 25, 185), width=3)
        sd.line([(p[0] + 2, p[1] + 2) for p in pts], fill=(242, 210, 154, 105), width=1)

    simg = simg.filter(ImageFilter.SMOOTH_MORE)
    stone_path = os.path.join(OUT_DIR, "tex_door_sandstone.png")
    simg.save(stone_path)

    # 2. tex_door_bronze.png: Đồng cổ Ai Cập rèn tay có đinh tán & viền chạm
    bn = _noise_grid(S, S, 16, 811)
    bf = _noise_grid(S, S, 4, 812)
    barr = np.zeros((S, S, 3), dtype=np.float32)
    barr[..., 0] = 0.57 + (bn - 0.5) * 0.14 + (bf - 0.5) * 0.06
    barr[..., 1] = 0.41 + (bn - 0.5) * 0.12 + (bf - 0.5) * 0.05
    barr[..., 2] = 0.19 + (bn - 0.5) * 0.07
    bimg = Image.fromarray(np.clip(barr * 255, 0, 255).astype(np.uint8), mode="RGB")
    bd = ImageDraw.Draw(bimg, "RGBA")
    bd.rectangle([16, 16, S - 16, S - 16], outline=(232, 186, 84, 200), width=10)
    bd.rectangle([30, 30, S - 30, S - 30], outline=(68, 42, 18, 210), width=6)
    for rx in (58, S - 58):
        for ry in (58, S // 2, S - 58):
            bd.ellipse([rx - 13, ry - 13, rx + 13, ry + 13], fill=(64, 40, 18, 220))
            bd.ellipse([rx - 9, ry - 9, rx + 9, ry + 9], fill=(238, 190, 82, 245))
            bd.arc([rx - 8, ry - 8, rx + 8, ry + 8], 200, 340, fill=(255, 240, 182, 225), width=3)
    bimg = bimg.filter(ImageFilter.SMOOTH)
    bronze_path = os.path.join(OUT_DIR, "tex_door_bronze.png")
    bimg.save(bronze_path)

    # 3. tex_door_rune_off.png: Đá ngọc & cổ ngữ trạng thái TẮT/khóa (hổ phách trầm nổi hoa văn)
    rn1 = _noise_grid(S, S, 18, 821)
    rn2 = _noise_grid(S, S, 6, 822)
    off_arr = np.zeros((S, S, 3), dtype=np.float32)
    off_arr[..., 0] = 0.38 + (rn1 - 0.5) * 0.10 + (rn2 - 0.5) * 0.05
    off_arr[..., 1] = 0.25 + (rn1 - 0.5) * 0.08 + (rn2 - 0.5) * 0.04
    off_arr[..., 2] = 0.14 + (rn1 - 0.5) * 0.05 + (rn2 - 0.5) * 0.03
    off_img = Image.fromarray(np.clip(off_arr * 255, 0, 255).astype(np.uint8), mode="RGB")
    od = ImageDraw.Draw(off_img, "RGBA")
    cx, cy = S // 2, S // 2
    for rad in (210, 165, 115, 65):
        od.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], outline=(206, 146, 62, 210), width=7)
    for ang_deg in range(0, 360, 45):
        ang = math.radians(ang_deg)
        od.line(
            [(cx + math.cos(ang) * 65, cy + math.sin(ang) * 65),
             (cx + math.cos(ang) * 210, cy + math.sin(ang) * 210)],
            fill=(196, 138, 56, 195),
            width=6,
        )
    off_img = off_img.filter(ImageFilter.SMOOTH)
    off_path = os.path.join(OUT_DIR, "tex_door_rune_off.png")
    off_img.save(off_path)

    # 4. tex_door_rune_lit.png: Đá ngọc & cổ ngữ trạng thái BẬT/bùng sáng vàng cam
    yy, xx = np.mgrid[0:S, 0:S]
    dist = np.sqrt(((xx - cx) / (S * 0.5)) ** 2 + ((yy - cy) / (S * 0.5)) ** 2)
    glow = np.clip(1.0 - dist * 0.85, 0.0, 1.0) ** 1.4
    lit_arr = np.zeros((S, S, 3), dtype=np.float32)
    lit_arr[..., 0] = np.clip(0.95 + glow * 0.05, 0.0, 1.0)
    lit_arr[..., 1] = np.clip(0.56 + glow * 0.38 + (rn2 - 0.5) * 0.05, 0.0, 1.0)
    lit_arr[..., 2] = np.clip(0.12 + (glow ** 2.2) * 0.65, 0.0, 1.0)
    lit_img = Image.fromarray(np.clip(lit_arr * 255, 0, 255).astype(np.uint8), mode="RGB")
    ld = ImageDraw.Draw(lit_img, "RGBA")
    for rad in (210, 165, 115, 65):
        ld.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], outline=(255, 245, 190, 230), width=6)
    for ang_deg in range(0, 360, 45):
        ang = math.radians(ang_deg)
        ld.line(
            [(cx + math.cos(ang) * 65, cy + math.sin(ang) * 65),
             (cx + math.cos(ang) * 210, cy + math.sin(ang) * 210)],
            fill=(255, 238, 175, 210),
            width=5,
        )
    lit_img = lit_img.filter(ImageFilter.SMOOTH)
    lit_path = os.path.join(OUT_DIR, "tex_door_rune_lit.png")
    lit_img.save(lit_path)

    return stone_path, bronze_path, off_path, lit_path


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_door_sandstone.png"),
        os.path.join(OUT_DIR, "tex_door_bronze.png"),
        os.path.join(OUT_DIR, "tex_door_rune_off.png"),
        os.path.join(OUT_DIR, "tex_door_rune_lit.png"),
    )


def make_tex_mat(name, img_path, roughness=0.86, metallic=0.0, tint=(1, 1, 1, 1), emit_strength=0.0):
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
        bsdf.inputs["Specular IOR Level"].default_value = 0.28
    if emit_strength > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tx.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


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
        return bev.get("verts", [])
    return vs


def add_oct_ring_disc(bm, center, radius_x, radius_z, depth_y, mat_idx=0, bevel_inset=0.0):
    """Đĩa bát giác dày theo trục Y (mặt trước +Y)."""
    rot = Matrix.Rotation(math.pi * 0.5, 4, "X")
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=8,
        radius1=1.0,
        radius2=max(0.25, 1.0 - bevel_inset),
        depth=depth_y,
    )
    vs = ret["verts"]
    xf = Matrix.Translation(center) @ Matrix.Diagonal((radius_x, 1.0, radius_z, 1.0)) @ rot
    bmesh.ops.transform(bm, matrix=xf, verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx
    return vs


def add_cylinder_seg(bm, p0, p1, r0, r1, segs=6, mat_idx=0):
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


def add_chain_link(bm, center, tangent_dir, roll_angle, length=0.42, width=0.24, bar_r=0.052, mat_idx=0):
    """Dựng 1 mắt xích đồng 3D hình chữ nhật vát góc gồm 4 thanh trụ khép kín."""
    t_dir = Vector(tangent_dir).normalized()
    # Trục local: Z_loc = t_dir, Y_loc = hướng pháp tuyến +Y (hoặc gần +Y), X_loc = Z_loc x Y_loc
    up_ref = Vector((0.0, 1.0, 0.0))
    if abs(t_dir.dot(up_ref)) > 0.95:
        up_ref = Vector((1.0, 0.0, 0.0))
    x_loc = up_ref.cross(t_dir).normalized()
    y_loc = t_dir.cross(x_loc).normalized()

    # Xoay mắt xích quanh trục dây xích t_dir theo roll_angle (0° hoặc 90°)
    c, s = math.cos(roll_angle), math.sin(roll_angle)
    u_vec = x_loc * c + y_loc * s
    hl = length * 0.5
    hw = width * 0.5

    ctr = Vector(center)
    corners = [
        ctr - t_dir * hl - u_vec * hw,
        ctr - t_dir * hl + u_vec * hw,
        ctr + t_dir * hl + u_vec * hw,
        ctr + t_dir * hl - u_vec * hw,
    ]
    for i in range(4):
        p_a = corners[i]
        p_b = corners[(i + 1) % 4]
        # Kéo dài nhẹ mỗi cạnh để các góc giao khớp kín không hở khe
        d = (p_b - p_a).normalized()
        add_cylinder_seg(bm, p_a - d * (bar_r * 0.65), p_b + d * (bar_r * 0.65), bar_r, bar_r, segs=6, mat_idx=mat_idx)


def box_uv_unwrap(bm, scale=0.28):
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if az >= ax and az >= ay:
                lp[uv_layer].uv = (v.x * scale + 0.5, v.y * scale + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv_layer].uv = (v.y * scale + 0.5, v.z * scale)
            else:
                lp[uv_layer].uv = (v.x * scale + 0.5, v.z * scale)


def planar_gem_uv(bm, cx, cz, radius):
    uv_layer = bm.loops.layers.uv.verify()
    inv = 0.5 / max(radius, 0.01)
    for f in bm.faces:
        f.smooth = False
        for lp in f.loops:
            v = lp.vert.co
            lp[uv_layer].uv = (0.5 + (v.x - cx) * inv, 0.5 + (v.z - cz) * inv)


def create_mesh_obj(name, bm, mats, parent_col):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    parent_col.objects.link(obj)
    for poly in obj.data.polygons:
        poly.use_smooth = False
    return obj


def build_leaf_bm(side_sign):
    """
    Dựng 1 cánh cửa đá phong ấn:
      side_sign = +1.0 -> DoorLeaf_Left  (x in [+0.03, +3.90])
      side_sign = -1.0 -> DoorLeaf_Right (x in [-3.90, -0.03])
    Slot material: 0 = mat_door_sandstone, 1 = mat_door_sandstone_dark, 2 = mat_door_bronze
    """
    STONE, DARK, BRONZE = 0, 1, 2
    bm = bmesh.new()

    x_inner = side_sign * 0.03
    x_outer = side_sign * 3.90
    x_mid = (x_inner + x_outer) * 0.5
    leaf_w = abs(x_outer - x_inner)  # 3.87m

    # Thân tấm cửa chính (dày 0.84m: y in [-0.45, +0.39], cao 7.30m: z in [0.0, 7.30])
    add_box(bm, (x_mid, -0.03, 3.65), (leaf_w, 0.84, 7.30), mat_idx=STONE, bevel=0.04)

    # Khung viền đá sa thạch sậm ở mép ngoài, trên, dưới và 2 sống dọc chia panô
    add_box(bm, (x_outer - side_sign * 0.24, 0.00, 3.65), (0.48, 0.96, 7.30), mat_idx=DARK, bevel=0.03)
    add_box(bm, (x_mid, 0.00, 0.28), (leaf_w, 0.98, 0.56), mat_idx=DARK, bevel=0.03)
    add_box(bm, (x_mid, 0.00, 7.00), (leaf_w, 0.98, 0.60), mat_idx=DARK, bevel=0.03)
    add_box(bm, (x_inner + side_sign * 0.16, 0.02, 3.65), (0.28, 0.92, 6.72), mat_idx=DARK, bevel=0.02)

    # Hai tấm panô đá nổi trên và dưới (tạo chiều sâu chạm khắc mặt trước +Y và mặt sau -Y)
    for y_face in (0.41, -0.45):
        add_box(bm, (x_mid, y_face, 5.15), (2.72, 0.10, 1.85), mat_idx=STONE, bevel=0.02)
        add_box(bm, (x_mid, y_face, 2.15), (2.72, 0.10, 1.85), mat_idx=STONE, bevel=0.02)

    # 2 dải đai đồng rèn bắt ngang phía trên & phía dưới cánh cửa
    for bz in (1.15, 6.15):
        add_box(bm, (x_mid, 0.01, bz), (leaf_w - 0.12, 0.94, 0.36), mat_idx=BRONZE, bevel=0.03)
        # Đinh tán đồng dọc theo đai
        for rx in (0.65, 1.45, 2.35, 3.25):
            add_box(bm, (side_sign * rx, 0.49, bz), (0.14, 0.08, 0.14), mat_idx=BRONZE, bevel=0.02)

    # 2 Móc neo xích đồng lớn ở góc ngoài trên & dưới (nơi gắn 4 dây xích chữ X)
    for az in (1.15, 6.15):
        ax = side_sign * 3.35
        add_box(bm, (ax, 0.46, az), (0.36, 0.18, 0.36), mat_idx=BRONZE, bevel=0.03)
        add_oct_ring_disc(bm, (ax, 0.54, az), 0.19, 0.19, 0.12, mat_idx=BRONZE, bevel_inset=0.15)

    # Khung viền bát giác bằng đồng & đá của Ổ KHÓA (tại x = ±1.95, z = 3.65)
    lx = side_sign * 1.95
    lz = 3.65
    add_oct_ring_disc(bm, (lx, 0.43, lz), 0.84, 0.84, 0.14, mat_idx=DARK, bevel_inset=0.12)
    add_oct_ring_disc(bm, (lx, 0.48, lz), 0.72, 0.72, 0.12, mat_idx=BRONZE, bevel_inset=0.16)

    # Máng đá & viền đồng dẫn đường cổ ngữ từ ổ khóa vào mép giữa cửa
    pipe_cx = side_sign * 1.02
    add_box(bm, (pipe_cx, 0.44, lz), (1.35, 0.14, 0.34), mat_idx=BRONZE, bevel=0.02)

    box_uv_unwrap(bm, scale=0.25)
    return bm


def build_lock_gem_bm(side_sign):
    """
    Viên ngọc phong ấn + dải rãnh cổ ngữ nối vào tâm cửa cho 1 bên ổ khóa.
      side_sign = +1.0 -> LockGem_Left  (x = +1.95)
      side_sign = -1.0 -> LockGem_Right (x = -1.95)
    """
    bm = bmesh.new()
    lx = side_sign * 1.95
    lz = 3.65

    # Lõi ngọc bát giác giật cấp nổi rõ ở mặt trước (y = +0.52..+0.64)
    add_oct_ring_disc(bm, (lx, 0.54, lz), 0.48, 0.48, 0.12, mat_idx=0, bevel_inset=0.18)
    ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.38)
    vs = ret["verts"]
    xf = Matrix.Translation((lx, 0.58, lz)) @ Matrix.Diagonal((1.0, 0.45, 1.0, 1.0))
    bmesh.ops.transform(bm, matrix=xf, verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = 0

    # Dải thanh cổ ngữ phát sáng chạy từ ổ khóa vào gần huy hiệu trung tâm
    add_box(bm, (side_sign * 1.08, 0.51, lz), (1.05, 0.08, 0.14), mat_idx=0, bevel=0.015)

    planar_gem_uv(bm, lx, lz, 0.54)
    return bm


def build_center_seal_bm():
    """
    Huy hiệu Mặt Trời có cánh / Scarab bằng đồng cổ khóa ngang khe ghép 2 cánh cửa (x=0, z=3.65).
    Slot material: 0 = mat_door_bronze, 1 = mat_door_sandstone_dark, 2 = mat_center_seal_core
    """
    BRONZE, DARK, CORE = 0, 1, 2
    bm = bmesh.new()
    cz = 3.65

    # Bệ bát giác đồng lớn chặn ngang khe giữa cửa
    add_oct_ring_disc(bm, (0.0, 0.48, cz), 0.92, 0.92, 0.20, mat_idx=DARK, bevel_inset=0.12)
    add_oct_ring_disc(bm, (0.0, 0.56, cz), 0.78, 0.78, 0.16, mat_idx=BRONZE, bevel_inset=0.16)

    # Cánh chim mặt trời Ai Cập 3 tầng xòe ngang 2 bên huy hiệu
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 0.72, 0.52, cz + 0.18), (0.68, 0.14, 0.22), mat_idx=BRONZE, bevel=0.02)
        add_box(bm, (sx * 0.66, 0.52, cz - 0.04), (0.54, 0.13, 0.16), mat_idx=BRONZE, bevel=0.02)
        add_box(bm, (sx * 0.56, 0.52, cz - 0.22), (0.38, 0.12, 0.14), mat_idx=BRONZE, bevel=0.02)

    # Thân Bọ Hung Scarab / Đĩa Mặt Trời nổi ở giữa
    add_oct_ring_disc(bm, (0.0, 0.63, cz), 0.40, 0.48, 0.14, mat_idx=CORE, bevel_inset=0.22)
    # 4 trụ neo xích ở 4 góc huy hiệu trung tâm
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            add_box(bm, (sx * 0.52, 0.58, cz + sz * 0.42), (0.20, 0.18, 0.20), mat_idx=BRONZE, bevel=0.02)

    box_uv_unwrap(bm, scale=0.45)
    return bm


def build_chains_bm():
    """
    4 dải xiềng xích đồng 3D mắt xích thật căng hình chữ X từ 4 móc neo góc của 2 cánh cửa
    tới 4 móc neo của CenterSeal — đi lướt trên/dưới, KHÔNG che 2 viên ngọc LockGem_Left/Right.
    """
    bm = bmesh.new()
    segments = [
        # (start_anchor, end_seal_anchor) - móc neo ăn sâu nhẹ vào khối chốt để khít 100%
        (Vector(( 3.35, 0.54, 6.15)), Vector(( 0.48, 0.60, 4.04))),  # Góc trên-trái -> tâm
        (Vector((-3.35, 0.54, 6.15)), Vector((-0.48, 0.60, 4.04))),  # Góc trên-phải -> tâm
        (Vector(( 3.35, 0.54, 1.15)), Vector(( 0.48, 0.60, 3.26))),  # Góc dưới-trái -> tâm
        (Vector((-3.35, 0.54, 1.15)), Vector((-0.48, 0.60, 3.26))),  # Góc dưới-phải -> tâm
    ]
    for p0, p1 in segments:
        vec = p1 - p0
        total_len = vec.length
        t_dir = vec.normalized()
        step = 0.25
        count = max(4, int(round(total_len / step)))
        for idx in range(count + 1):
            t = idx / max(1, count)
            # Độ võng nhẹ tự nhiên ra phía trước +Y ở đoạn giữa dây xích
            sag_y = 0.04 * math.sin(t * math.pi)
            pos = p0.lerp(p1, t) + Vector((0.0, sag_y, 0.0))
            roll = (math.pi * 0.5) if (idx % 2 == 1) else 0.0
            add_chain_link(bm, pos, t_dir, roll, length=0.38, width=0.23, bar_r=0.050, mat_idx=0)

    box_uv_unwrap(bm, scale=0.55)
    return bm


def build_door():
    stone_p, bronze_p, off_p, lit_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_stone = make_tex_mat("mat_door_sandstone", stone_p, roughness=0.88, metallic=0.0, tint=(0.82, 0.65, 0.42, 1.0))
    mat_dark = make_tex_mat("mat_door_sandstone_dark", stone_p, roughness=0.90, metallic=0.0, tint=(0.60, 0.45, 0.28, 1.0))
    mat_bronze = make_tex_mat("mat_door_bronze", bronze_p, roughness=0.42, metallic=0.68, tint=(0.58, 0.42, 0.20, 1.0))

    # Tách riêng 2 material cho 2 ổ khóa Trái/Phải để bật sáng độc lập trong Godot
    mat_lock_l = make_tex_mat("mat_lock_rune_left", off_p, roughness=0.45, metallic=0.15, tint=(0.24, 0.17, 0.13, 1.0))
    mat_lock_r = make_tex_mat("mat_lock_rune_right", off_p, roughness=0.45, metallic=0.15, tint=(0.24, 0.17, 0.13, 1.0))
    mat_core = make_tex_mat("mat_center_seal_core", off_p, roughness=0.38, metallic=0.25, tint=(0.30, 0.22, 0.16, 1.0))

    leaf_mats = [mat_stone, mat_dark, mat_bronze]
    create_mesh_obj("DoorLeaf_Left", build_leaf_bm(+1.0), leaf_mats, col)
    create_mesh_obj("DoorLeaf_Right", build_leaf_bm(-1.0), leaf_mats, col)
    create_mesh_obj("LockGem_Left", build_lock_gem_bm(+1.0), [mat_lock_l], col)
    create_mesh_obj("LockGem_Right", build_lock_gem_bm(-1.0), [mat_lock_r], col)
    create_mesh_obj("CenterSeal", build_center_seal_bm(), [mat_bronze, mat_dark, mat_core], col)
    create_mesh_obj("SealChains", build_chains_bm(), [mat_bronze], col)

    blend_path = os.path.join(OUT_DIR, "pyramid_sealed_door.blend")
    glb_path = os.path.join(OUT_DIR, "pyramid_sealed_door.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
    )
    print(f"DONE pyramid_sealed_door (6 objects, lit tex ready: {os.path.basename(lit_p)}) -> {glb_path}")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build_door()
