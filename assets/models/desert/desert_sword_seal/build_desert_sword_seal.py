"""
Tạo asset 3D: Trụ Dây Bùa Kiếm Cổ Đại (Desert Sword Seal Pillar)
Thư mục nguồn: assets/models/desert/desert_sword_seal/
Đầu ra:
  - tex_sword_seal_stone.png (512x512 đá sa thạch tàn tích chạm khắc cổ ngữ)
  - tex_sword_seal_cloth.png (512x512 dải vải bùa đỏ sẫm & chỉ vàng phong ấn Ai Cập)
  - tex_sword_seal_metal.png (512x512 đồng cổ & ngọc bích phát sáng)
  - desert_sword_seal.blend
  - desert_sword_seal.glb
Tách sẵn 3 mesh object để làm hiệu ứng chém đứt dây bùa trong Godot:
  1. SealPillarBase  (Bệ đá bát giác + thân trụ + biểu tượng Thanh Kiếm đồng dập nổi rõ)
  2. SealWraps       (Dải băng bùa chéo X + dây buộc + 4 đuôi vải rủ + khóa đồng ở giữa — chém bằng Kiếm để đứt)
  3. SealCoreCrystal (Tinh thể ngọc phong ấn phát sáng lơ lửng trên đài chấu đồng ở đỉnh trụ)
Quy ước: min_z = 0.0 (Godot min_y = 0.0), mặt chính hướng Blender -Y (Godot +Z).
Kích thước mục tiêu (Godot X × Y × Z): ~1.70m × ~3.10m × ~1.70m.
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

    # 1. tex_sword_seal_stone.png: Sa thạch khắc rãnh cổ ngữ
    n1 = _noise_grid(S, S, 48, 2101)
    n2 = _noise_grid(S, S, 8, 2102)
    sarr = np.zeros((S, S, 3), dtype=np.float32)
    sarr[..., 0] = 0.74 + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.06
    sarr[..., 1] = 0.59 + (n1 - 0.5) * 0.10 + (n2 - 0.5) * 0.05
    sarr[..., 2] = 0.40 + (n1 - 0.5) * 0.07 + (n2 - 0.5) * 0.04
    stone_img = Image.fromarray(np.clip(sarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(stone_img, "RGBA")
    for y_l in range(0, S, 64):
        sd.line([(0, y_l), (S, y_l)], fill=(78, 56, 30, 170), width=3)
        sd.line([(0, y_l + 4), (S, y_l + 4)], fill=(235, 205, 155, 95), width=2)
    stone_p = os.path.join(OUT_DIR, "tex_sword_seal_stone.png")
    stone_img.save(stone_p)

    # 2. tex_sword_seal_cloth.png: Dải vải bùa đỏ thẫm viền chỉ vàng & cổ ngữ phong ấn
    n3 = _noise_grid(S, S, 16, 2121)
    n4 = _noise_grid(S, S, 4, 2122)
    carr = np.zeros((S, S, 3), dtype=np.float32)
    carr[..., 0] = 0.72 + (n3 - 0.5) * 0.12 + (n4 - 0.5) * 0.07
    carr[..., 1] = 0.22 + (n3 - 0.5) * 0.08 + (n4 - 0.5) * 0.04
    carr[..., 2] = 0.14 + (n3 - 0.5) * 0.06 + (n4 - 0.5) * 0.03
    cloth_img = Image.fromarray(np.clip(carr * 255, 0, 255).astype(np.uint8), mode="RGB")
    cd = ImageDraw.Draw(cloth_img, "RGBA")
    # Sợi dệt dọc & viền vàng 2 mép
    for x in range(0, S, 8):
        cd.line([(x, 0), (x, S)], fill=(96, 22, 14, 55), width=2)
    for band_y in range(0, S, 128):
        cd.rectangle([0, band_y, S, band_y + 10], fill=(232, 186, 68, 220))
        cd.rectangle([0, band_y + 106, S, band_y + 116], fill=(232, 186, 68, 220))
        # Ký tự bùa nhỏ lặp dọc theo dải băng
        for rx in range(24, S, 64):
            ry = band_y + 58
            cd.polygon([(rx, ry - 22), (rx + 12, ry), (rx, ry + 22), (rx - 12, ry)], outline=(245, 206, 98, 210), width=3)
            cd.ellipse([rx - 4, ry - 4, rx + 4, ry + 4], fill=(255, 228, 120, 220))
    cloth_p = os.path.join(OUT_DIR, "tex_sword_seal_cloth.png")
    cloth_img.save(cloth_p)

    # 3. tex_sword_seal_metal.png: Đồng cổ vàng rèn tay
    gn1 = _noise_grid(S, S, 24, 2141)
    marr = np.zeros((S, S, 3), dtype=np.float32)
    marr[..., 0] = 0.80 + (gn1 - 0.5) * 0.14
    marr[..., 1] = 0.62 + (gn1 - 0.5) * 0.12
    marr[..., 2] = 0.25 + (gn1 - 0.5) * 0.08
    metal_img = Image.fromarray(np.clip(marr * 255, 0, 255).astype(np.uint8), mode="RGB")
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


def add_poly_prism(bm, tiers, segments=8, mat_idx=0, rot_z=0.0):
    rings = []
    for z, r in tiers:
        ring = []
        for i in range(segments):
            ang = rot_z + 2.0 * math.pi * i / segments
            ring.append(bm.verts.new(Vector((math.cos(ang) * r, math.sin(ang) * r, z))))
        rings.append(ring)
    faces = [bm.faces.new(list(reversed(rings[0]))), bm.faces.new(rings[-1])]
    for ri in range(len(rings) - 1):
        a, b = rings[ri], rings[ri + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            faces.append(bm.faces.new([a[i], a[ni], b[ni], b[i]]))
    for f in faces:
        f.material_index = mat_idx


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
    """Slot 0: Stone, 1: DarkStone, 2: Bronze."""
    STONE, DARK, BRONZE = 0, 1, 2
    bm = bmesh.new()

    # Bệ bát giác 2 tầng (r = 0.85m, z = 0..0.46m)
    add_poly_prism(bm, [(0.0, 0.86), (0.24, 0.82), (0.26, 0.68), (0.48, 0.64)], segments=8, mat_idx=DARK, rot_z=math.pi / 8.0)
    add_poly_prism(bm, [(0.22, 0.72), (0.28, 0.72)], segments=8, mat_idx=BRONZE, rot_z=math.pi / 8.0)

    # Thân trụ đá vát côn 8 cạnh bo góc (z = 0.48..2.38m)
    add_poly_prism(bm, [(0.48, 0.56), (2.28, 0.42), (2.40, 0.48)], segments=8, mat_idx=STONE, rot_z=math.pi / 8.0)

    # Đai đồng & Chấu ngàm 4 cạnh giữ viên ngọc đỉnh trụ (z = 2.38..2.75m)
    add_poly_prism(bm, [(2.34, 0.50), (2.48, 0.50)], segments=8, mat_idx=BRONZE, rot_z=math.pi / 8.0)
    add_box(bm, (0.0, 0.0, 2.48), (0.64, 0.64, 0.14), mat_idx=DARK, bevel=0.02)
    for i in range(4):
        ang = math.pi * 0.25 + i * math.pi * 0.5
        cx, cy = math.cos(ang) * 0.34, math.sin(ang) * 0.34
        add_box(bm, (cx, cy, 2.66), (0.11, 0.11, 0.36), mat_idx=BRONZE, rot_euler=(0.0, 0.0, ang), bevel=0.015)

    # Biểu tượng Thanh Kiếm đồng dập nổi ở mặt trước (-Y) & mặt sau (+Y) phía trên và dưới phần dây quấn -> gợi ý dùng KIẾM!
    for sy in (-1.0, 1.0):
        fy = sy * 0.50
        # Mũi kiếm hướng xuống dưới chân trụ & chuôi/lá chắn kiếm nổi bật phía trên dây quấn
        add_box(bm, (0.0, fy * 0.90, 2.08), (0.09, 0.10, 0.48), mat_idx=BRONZE, bevel=0.015)
        add_box(bm, (0.0, fy * 0.90, 2.20), (0.36, 0.12, 0.09), mat_idx=BRONZE, bevel=0.015)
        add_box(bm, (0.0, fy * 0.90, 2.33), (0.14, 0.12, 0.14), mat_idx=BRONZE, rot_euler=(0.0, math.pi * 0.25, 0.0), bevel=0.01)
        # Mũi kiếm thò xuống sát phần chân trụ
        add_box(bm, (0.0, fy * 1.02, 0.66), (0.10, 0.10, 0.34), mat_idx=BRONZE, bevel=0.015)

    box_uv(bm, scale=0.62)
    return bm


def build_wraps_bm():
    """Slot 0: Cloth (dải vải bùa đỏ viền vàng), 1: Bronze (ấn khóa đồng). Bị chém đứt bằng Kiếm!"""
    CLOTH, BRONZE = 0, 1
    bm = bmesh.new()

    # Hai dải đai vải phong ấn quấn chéo chữ X quanh phần giữa thân trụ (z = 0.95..1.92m)
    add_box(bm, (0.0, 0.0, 1.44), (1.02, 1.02, 0.26), mat_idx=CLOTH, rot_euler=(0.30, 0.14, 0.0), bevel=0.03)
    add_box(bm, (0.0, 0.0, 1.44), (1.02, 1.02, 0.26), mat_idx=CLOTH, rot_euler=(-0.30, -0.14, 0.0), bevel=0.03)
    # Vòng thắt lưng bùa nằm ngang giữ chặt giữa
    add_poly_prism(bm, [(1.30, 0.56), (1.58, 0.56)], segments=8, mat_idx=CLOTH, rot_z=math.pi / 8.0)

    # 4 đuôi vải bùa buông rủ ở 4 góc/cạnh (phấp phới quanh trụ)
    for i in range(4):
        ang = i * math.pi * 0.5
        rx, ry = math.cos(ang) * 0.56, math.sin(ang) * 0.56
        tilt_x = math.sin(ang) * 0.16
        tilt_y = -math.cos(ang) * 0.16
        add_box(bm, (rx, ry, 1.06), (0.28, 0.06, 0.72), mat_idx=CLOTH, rot_euler=(tilt_x, tilt_y, ang + math.pi * 0.5), bevel=0.01)

    # Ấn khóa đồng khắc chữ trên mặt trước (-Y) và mặt sau (+Y) ở tâm nút thắt
    for sy in (-1.0, 1.0):
        add_box(bm, (0.0, sy * 0.58, 1.44), (0.34, 0.12, 0.34), mat_idx=BRONZE, rot_euler=(0.0, math.pi * 0.25, 0.0), bevel=0.02)

    box_uv(bm, scale=0.85)
    return bm


def build_crystal_bm():
    """Tinh thể ngọc phong ấn đỉnh trụ (z = 2.60..3.12m)."""
    CORE, BRONZE = 0, 1
    bm = bmesh.new()
    # Khối tinh thể 2 đầu nhọn 6 cạnh
    add_poly_prism(
        bm,
        [(2.56, 0.02), (2.78, 0.22), (2.94, 0.22), (3.14, 0.02)],
        segments=6,
        mat_idx=CORE,
    )
    # Vòng kim loại nhỏ bao quanh tinh thể
    for i in range(8):
        a0 = 2.0 * math.pi * i / 8.0
        cx, cy = math.cos(a0) * 0.29, math.sin(a0) * 0.29
        add_box(bm, (cx, cy, 2.86), (0.26, 0.06, 0.06), mat_idx=BRONZE, rot_euler=(0.0, 0.0, a0 + math.pi * 0.5), bevel=0.01)
    box_uv(bm, scale=1.0)
    return bm


def build_sword_seal():
    stone_p, cloth_p, metal_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_seal_stone", stone_p, roughness=0.88, metallic=0.0, tint=(0.76, 0.61, 0.42, 1.0))
    mat_dark = make_mat("mat_seal_stone_dark", stone_p, roughness=0.90, metallic=0.0, tint=(0.56, 0.42, 0.28, 1.0))
    mat_bronze = make_mat("mat_seal_bronze", metal_p, roughness=0.38, metallic=0.72, tint=(0.82, 0.64, 0.26, 1.0))
    mat_cloth = make_mat("mat_seal_cloth", cloth_p, roughness=0.78, metallic=0.0, tint=(0.76, 0.24, 0.16, 1.0))
    mat_core = make_mat(
        "mat_seal_core",
        img_path=None,
        roughness=0.18,
        metallic=0.10,
        tint=(0.24, 0.92, 0.78, 1.0),
        emission=(0.18, 0.95, 0.80, 1.0),
        emission_strength=1.8,
    )

    create_obj("SealPillarBase", build_base_bm(), [mat_stone, mat_dark, mat_bronze], col)
    create_obj("SealWraps", build_wraps_bm(), [mat_cloth, mat_bronze], col)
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
