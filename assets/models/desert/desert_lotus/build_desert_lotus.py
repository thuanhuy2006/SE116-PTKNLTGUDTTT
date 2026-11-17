"""
Tạo asset 3D: Desert Lotus (Lá Sen & Hoa Súng Stylized Ao Làng)
Thư mục nguồn: assets/models/desert/desert_lotus/
Đầu ra: tex_lotus_pad.png, tex_lotus_petal.png, desert_lotus.blend, desert_lotus.glb
Cấu trúc (khớp entities/objects/day_night_objects/lotus.gd):
  - Pad    (lá sen khoét khuyết V tự nhiên + gân lá vẽ tay)
  - Flower (đóa hoa súng 2 tầng cánh + nhụy vàng)
Quy ước: min_z = 0, đường kính lá ~2.0m, cao tổng ~0.58m.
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


def _noise(h, w, s, seed):
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // s), max(2, w // s)
    g = rng.random((gh, gw), dtype=np.float32)
    return np.asarray(Image.fromarray((g * 255).astype(np.uint8), "L").resize((w, h), Image.Resampling.BICUBIC), np.float32) / 255.0


def generate_textures():
    S = 512
    n1 = _noise(S, S, 24, 1001)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / (S * 0.5) - 1.0
    rr = np.sqrt(xx * xx + yy * yy)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    # Xanh ngọc lục tươi chuyển đậm ở rìa lá
    arr[..., 0] = np.clip(0.18 + 0.14 * (1.0 - rr) + (n1 - 0.5) * 0.08, 0.0, 1.0)
    arr[..., 1] = np.clip(0.56 + 0.18 * (1.0 - rr) + (n1 - 0.5) * 0.10, 0.0, 1.0)
    arr[..., 2] = np.clip(0.24 + 0.10 * (1.0 - rr) + (n1 - 0.5) * 0.06, 0.0, 1.0)
    pimg = Image.fromarray((arr * 255).astype(np.uint8), "RGB")
    pd = ImageDraw.Draw(pimg, "RGBA")
    cx, cy = S // 2, S // 2
    for deg in range(15, 345, 30):
        a = math.radians(deg)
        pd.line([(cx, cy), (cx + math.cos(a) * 235, cy + math.sin(a) * 235)], fill=(142, 224, 118, 170), width=5)
    pd.ellipse([cx - 245, cy - 245, cx + 245, cy + 245], outline=(32, 92, 36, 200), width=10)
    pad_p = os.path.join(OUT_DIR, "tex_lotus_pad.png")
    pimg.filter(ImageFilter.SMOOTH_MORE).save(pad_p)

    # Cánh hoa sen hồng chuyển vàng ở chân nhụy
    F = 256
    gy = np.linspace(0.0, 1.0, F, dtype=np.float32)[:, None]
    farr = np.zeros((F, F, 3), dtype=np.float32)
    farr[..., 0] = np.clip(0.98, 0.0, 1.0)
    farr[..., 1] = np.clip(0.45 + 0.42 * gy, 0.0, 1.0)
    farr[..., 2] = np.clip(0.68 - 0.35 * gy, 0.0, 1.0)
    petal_p = os.path.join(OUT_DIR, "tex_lotus_petal.png")
    Image.fromarray((farr * 255).astype(np.uint8), "RGB").save(petal_p)
    return pad_p, petal_p


def make_mat(name, path, rough=0.72, tint=(1, 1, 1, 1)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(path)
    tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return os.path.join(OUT_DIR, "tex_lotus_pad.png"), os.path.join(OUT_DIR, "tex_lotus_petal.png")


def build():
    pad_p, petal_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_pad = make_mat("mat_lotus_pad", pad_p, rough=0.75, tint=(0.24, 0.65, 0.28, 1.0))
    mat_petal = make_mat("mat_lotus_petal", petal_p, rough=0.55, tint=(0.98, 0.60, 0.78, 1.0))

    # 1. Pad: đĩa 14 cung khuyết hình chữ V (hở 1 khe nhỏ tự nhiên) + mép hơi cong lên
    bm_pad = bmesh.new()
    segs = 14
    r_out = 1.00
    h_pad = 0.12
    bot_c = bm_pad.verts.new((0.0, 0.0, 0.0))
    top_c = bm_pad.verts.new((0.0, 0.0, h_pad))
    ring_b, ring_t = [], []
    # Từ góc +14 deg đến +346 deg chừa khe V khuyết
    for i in range(segs + 1):
        t = float(i) / segs
        a = math.radians(14.0 + t * 332.0)
        rim_lift = 0.03 * abs(math.sin(a * 3.0))
        vx, vy = math.cos(a) * r_out, math.sin(a) * r_out
        ring_b.append(bm_pad.verts.new((vx * 0.94, vy * 0.94, 0.0)))
        ring_t.append(bm_pad.verts.new((vx, vy, h_pad + rim_lift)))
    for i in range(segs):
        bm_pad.faces.new((top_c, ring_t[i], ring_t[i + 1]))
        bm_pad.faces.new((bot_c, ring_b[i + 1], ring_b[i]))
        bm_pad.faces.new((ring_b[i], ring_b[i + 1], ring_t[i + 1], ring_t[i]))
    # Bịt 2 mặt vết khuyết chữ V
    bm_pad.faces.new((bot_c, ring_b[0], ring_t[0], top_c))
    bm_pad.faces.new((top_c, ring_t[-1], ring_b[-1], bot_c))

    uv_p = bm_pad.loops.layers.uv.verify()
    for f in bm_pad.faces:
        f.smooth = False
        f.material_index = 0
        for lp in f.loops:
            v = lp.vert.co
            lp[uv_p].uv = (v.x * 0.48 + 0.5, v.y * 0.48 + 0.5)
    m_pad = bpy.data.meshes.new("Pad_mesh")
    bm_pad.normal_update()
    bm_pad.to_mesh(m_pad)
    bm_pad.free()
    m_pad.materials.append(mat_pad)
    col.objects.link(bpy.data.objects.new("Pad", m_pad))

    # 2. Flower: hoa súng nhiều cánh xếp 2 vòng đặt lệch nhẹ (0.38, 0.0, 0.14)
    bm_fl = bmesh.new()
    for layer_idx, (n_pet, radius, tilt, len_p, z_off) in enumerate([(6, 0.18, 0.95, 0.34, 0.06), (5, 0.12, 0.55, 0.28, 0.14)]):
        for k in range(n_pet):
            a = (2.0 * math.pi * k) / n_pet + layer_idx * 0.52
            ret = bmesh.ops.create_cone(bm_fl, cap_ends=True, cap_tris=False, segments=4, radius1=0.11, radius2=0.02, depth=len_p)
            vs = ret["verts"]
            xf = (
                Matrix.Rotation(a, 4, "Z")
                @ Matrix.Translation((radius, 0.0, z_off))
                @ Matrix.Rotation(tilt, 4, "Y")
                @ Matrix.Translation((0.0, 0.0, len_p * 0.5))
                @ Matrix.Diagonal((0.75, 1.2, 1.0, 1.0))
            )
            bmesh.ops.transform(bm_fl, matrix=xf, verts=vs)
    # Nhụy giữa
    ret_st = bmesh.ops.create_uvsphere(bm_fl, u_segments=8, v_segments=5, radius=0.11)
    bmesh.ops.transform(bm_fl, matrix=Matrix.Translation((0.0, 0.0, 0.14)), verts=ret_st["verts"])

    uv_f = bm_fl.loops.layers.uv.verify()
    for f in bm_fl.faces:
        f.smooth = False
        f.material_index = 0
        for lp in f.loops:
            v = lp.vert.co
            lp[uv_f].uv = (0.5, max(0.0, min(1.0, v.z / 0.45)))
    m_fl = bpy.data.meshes.new("Flower_mesh")
    bm_fl.normal_update()
    bm_fl.to_mesh(m_fl)
    bm_fl.free()
    m_fl.materials.append(mat_petal)
    fl_obj = bpy.data.objects.new("Flower", m_fl)
    fl_obj.location = (0.36, 0.0, 0.12)
    col.objects.link(fl_obj)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "desert_lotus.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "desert_lotus.glb"), export_format="GLB", export_apply=True, export_yup=True)
    print("DONE desert_lotus")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
