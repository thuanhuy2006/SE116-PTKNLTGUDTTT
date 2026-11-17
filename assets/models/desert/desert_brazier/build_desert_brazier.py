"""
Tạo asset 3D: Desert Brazier (Chậu Đuốc Đá Sa Thạch & Đồng Đền Cổ)
Thư mục nguồn: assets/models/desert/desert_brazier/
Đầu ra:
  - tex_brazier_stone.png (512x512 hand-painted sandstone pedestal + lotus collar)
  - tex_brazier_metal.png (512x512 hand-painted dark hammered bronze + glowing embers)
  - tex_brazier_flame.png (256x256 stylized fire gradient)
  - desert_brazier.blend, desert_brazier.glb
Cấu trúc node trong .glb:
  - PedestalAndBowl (bệ đá chạm khắc + chân đồng + chậu than)
  - Flame             (lưỡi lửa stylized tách riêng để controller bật/tắt visible)
Quy ước: min_z = 0, cao ~2.15m (bao gồm ngọn lửa).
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
    return np.asarray(Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize((w, h), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0


def generate_textures():
    S = 512
    # 1. tex_brazier_stone.png: đá sa thạch chạm rãnh Ai Cập & họa tiết cánh sen
    n1 = _noise_grid(S, S, 24, 301)
    n2 = _noise_grid(S, S, 6, 302)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = 0.76 + (n1 - 0.5) * 0.14 + (n2 - 0.5) * 0.06
    arr[..., 1] = 0.58 + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.05
    arr[..., 2] = 0.36 + (n1 - 0.5) * 0.08
    img = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), mode="RGB")
    d = ImageDraw.Draw(img, "RGBA")
    for y in (128, 256, 384):
        d.line([(0, y), (S, y)], fill=(78, 48, 24, 200), width=5)
        d.line([(0, y + 4), (S, y + 4)], fill=(246, 214, 158, 150), width=3)
    # Cánh sen/rãnh dọc cổ bệ
    for x in range(16, S, 48):
        d.polygon([(x, 145), (x + 18, 128), (x + 36, 145), (x + 36, 244), (x, 244)], fill=(150, 102, 56, 85), outline=(88, 54, 26, 175))
        d.line([(x + 6, 150), (x + 6, 238)], fill=(242, 206, 148, 140), width=2)
    img = img.filter(ImageFilter.SMOOTH_MORE)
    stone_p = os.path.join(OUT_DIR, "tex_brazier_stone.png")
    img.save(stone_p)

    # 2. tex_brazier_metal.png: đồng đen rèn + viền vàng & đinh tán
    mn = _noise_grid(S, S, 12, 303)
    marr = np.zeros((S, S, 3), dtype=np.float32)
    marr[..., 0] = 0.28 + (mn - 0.5) * 0.12
    marr[..., 1] = 0.22 + (mn - 0.5) * 0.10
    marr[..., 2] = 0.17 + (mn - 0.5) * 0.08
    mimg = Image.fromarray(np.clip(marr * 255, 0, 255).astype(np.uint8), mode="RGB")
    md = ImageDraw.Draw(mimg, "RGBA")
    for band_y in (64, 192, 320, 448):
        md.rectangle([0, band_y - 12, S, band_y + 12], fill=(178, 134, 52, 165))
        for rx in range(24, S, 64):
            md.ellipse([rx - 7, band_y - 7, rx + 7, band_y + 7], fill=(245, 205, 110, 230), outline=(55, 36, 16, 220))
    metal_p = os.path.join(OUT_DIR, "tex_brazier_metal.png")
    mimg.save(metal_p)

    # 3. tex_brazier_flame.png: gradient lửa vàng cam stylized
    F = 256
    yy = np.linspace(0.0, 1.0, F, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, F, dtype=np.float32)[None, :]
    wave = np.sin(xx * math.pi * 6.0) * 0.08
    t = np.clip(yy + wave, 0.0, 1.0)
    farr = np.zeros((F, F, 3), dtype=np.float32)
    # Dưới (t=1 -> trắng vàng) lên trên (t=0 -> cam đỏ rực)
    farr[..., 0] = 1.0
    farr[..., 1] = np.clip(0.28 + 0.68 * t, 0.0, 1.0)
    farr[..., 2] = np.clip(0.05 + 0.55 * (t ** 2), 0.0, 1.0)
    flame_p = os.path.join(OUT_DIR, "tex_brazier_flame.png")
    Image.fromarray((farr * 255).astype(np.uint8), mode="RGB").save(flame_p)
    return stone_p, metal_p, flame_p


def make_mat(name, img_path, roughness=0.85, metallic=0.0, tint=(1, 1, 1, 1), emit=0.0):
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
    if emit > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tx.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def box_uv(bm, scale=0.45):
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if az >= ax and az >= ay:
                lp[uv].uv = (v.x * scale + 0.5, v.y * scale + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * scale + 0.5, v.z * scale + 0.5)
            else:
                lp[uv].uv = (v.x * scale + 0.5, v.z * scale + 0.5)


def add_prism(bm, z0, z1, r0, r1, segs=8, mat_idx=0, rot_offset=0.0):
    ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r0, radius2=r1, depth=(z1 - z0))
    vs = ret["verts"]
    xf = Matrix.Translation((0.0, 0.0, (z0 + z1) * 0.5)) @ Matrix.Rotation(rot_offset, 4, "Z")
    bmesh.ops.transform(bm, matrix=xf, verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx
    return vs


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_brazier_stone.png"),
        os.path.join(OUT_DIR, "tex_brazier_metal.png"),
        os.path.join(OUT_DIR, "tex_brazier_flame.png"),
    )


def build():
    stone_p, metal_p, flame_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_brazier_stone", stone_p, roughness=0.88, tint=(0.76, 0.58, 0.36, 1.0))
    mat_metal = make_mat("mat_brazier_metal", metal_p, roughness=0.45, metallic=0.65, tint=(0.30, 0.23, 0.18, 1.0))
    mat_ember = make_mat("mat_brazier_ember", flame_p, roughness=0.6, tint=(1.0, 0.45, 0.12, 1.0), emit=1.5)
    mat_flame = make_mat("mat_brazier_flame", flame_p, roughness=0.2, tint=(1.0, 0.62, 0.15, 1.0), emit=2.6)

    bm = bmesh.new()
    # Bệ bát giác bậc thang + cổ hoa sen
    add_prism(bm, 0.00, 0.24, 0.72, 0.66, segs=8, mat_idx=0, rot_offset=math.pi / 8.0)
    add_prism(bm, 0.24, 0.42, 0.58, 0.48, segs=8, mat_idx=0, rot_offset=math.pi / 8.0)
    add_prism(bm, 0.42, 0.96, 0.44, 0.38, segs=8, mat_idx=0, rot_offset=math.pi / 8.0)
    add_prism(bm, 0.96, 1.14, 0.42, 0.54, segs=8, mat_idx=0, rot_offset=math.pi / 8.0)
    # 4 chân đỡ bằng đồng rèn vươn ra giữ chậu lửa
    for k in range(4):
        ang = k * math.pi * 0.5 + math.pi * 0.25
        ret = bmesh.ops.create_cube(bm, size=1.0)
        vs = ret["verts"]
        bmesh.ops.transform(bm, matrix=Matrix.Rotation(ang, 4, "Z") @ Matrix.Translation((0.52, 0.0, 1.24)) @ Matrix.Diagonal((0.20, 0.14, 0.36, 1.0)), verts=vs)
        for f in {f for v in vs for f in v.link_faces}:
            f.material_index = 1
    # Chậu đồng rèn + vành miệng + lớp than đỏ
    add_prism(bm, 1.12, 1.46, 0.40, 0.68, segs=10, mat_idx=1)
    add_prism(bm, 1.46, 1.54, 0.72, 0.68, segs=10, mat_idx=1)
    add_prism(bm, 1.44, 1.52, 0.52, 0.46, segs=8, mat_idx=2)
    box_uv(bm, scale=0.45)

    m_base = bpy.data.meshes.new("BrazierBase_mesh")
    bm.normal_update()
    bm.to_mesh(m_base)
    bm.free()
    for m in (mat_stone, mat_metal, mat_ember):
        m_base.materials.append(m)
    obj_base = bpy.data.objects.new("BrazierBase", m_base)
    col.objects.link(obj_base)

    # Flame (nhiều lưỡi lửa stylized xếp tầng để controller ẩn/hiện)
    bm_fl = bmesh.new()
    flames = [
        ((0.0, 0.0, 1.48), 0.32, 0.72, 0.0, 0.0),
        ((0.14, 0.08, 1.48), 0.18, 0.50, 0.22, -0.15),
        ((-0.14, -0.06, 1.48), 0.19, 0.52, -0.20, 0.18),
        ((0.02, -0.14, 1.48), 0.16, 0.44, 0.18, 0.22),
    ]
    for pos, r, h, rx, ry in flames:
        ret = bmesh.ops.create_cone(bm_fl, cap_ends=True, cap_tris=False, segments=6, radius1=r, radius2=0.02, depth=h)
        vs = ret["verts"]
        xf = Matrix.Translation((pos[0], pos[1], pos[2] + h * 0.5)) @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(ry, 4, "Y")
        bmesh.ops.transform(bm_fl, matrix=xf, verts=vs)
    uv = bm_fl.loops.layers.uv.verify()
    for f in bm_fl.faces:
        f.smooth = False
        f.material_index = 0
        for lp in f.loops:
            v = lp.vert.co
            lp[uv].uv = (0.5 + v.x * 0.8, 1.0 - max(0.0, min(1.0, (v.z - 1.48) / 0.72)))
    m_fl = bpy.data.meshes.new("Flame_mesh")
    bm_fl.normal_update()
    bm_fl.to_mesh(m_fl)
    bm_fl.free()
    m_fl.materials.append(mat_flame)
    obj_fl = bpy.data.objects.new("Flame", m_fl)
    col.objects.link(obj_fl)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "desert_brazier.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "desert_brazier.glb"), export_format="GLB", export_apply=True, export_yup=True)
    print("DONE desert_brazier")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
