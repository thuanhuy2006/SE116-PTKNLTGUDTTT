"""
Tạo asset 3D: Desert Pressure Switch (Công Tắc Bàn Đạp Sa Mạc)
Thư mục nguồn: assets/models/desert/desert_pressure_switch/
Đầu ra: tex_switch_frame.png, tex_switch_plate.png, desert_pressure_switch.blend, desert_pressure_switch.glb
Cấu trúc:
  - Frame (viền đá sa thạch bát giác cố định trên mặt đất)
  - Plate (tấm mặt bàn đạp khắc rune có thể lún xuống theo pressure_switch.gd)
Quy ước: min_z = 0, đường kính ~2.1m, cao ~0.28m.
"""
import math
import os
import subprocess
import sys
import numpy as np

try:
    import bpy
    import bmesh
    from mathutils import Matrix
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
    n1 = _noise(S, S, 20, 801)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = 0.66 + (n1 - 0.5) * 0.14
    arr[..., 1] = 0.50 + (n1 - 0.5) * 0.12
    arr[..., 2] = 0.34 + (n1 - 0.5) * 0.08
    fimg = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), "RGB")
    fd = ImageDraw.Draw(fimg, "RGBA")
    for x in range(0, S, 128):
        fd.line([(x, 0), (x, S)], fill=(70, 44, 22, 180), width=4)
    frame_p = os.path.join(OUT_DIR, "tex_switch_frame.png")
    fimg.filter(ImageFilter.SMOOTH_MORE).save(frame_p)

    # Mặt bàn đạp chạm hoa văn mặt trời / bàn chân đồng cổ
    pimg = Image.new("RGB", (S, S), (176, 138, 86))
    pn = _noise(S, S, 12, 802)
    parr = np.asarray(pimg, np.float32) / 255.0 + (pn[..., None] - 0.5) * 0.12
    pimg = Image.fromarray(np.clip(parr * 255, 0, 255).astype(np.uint8), "RGB")
    pd = ImageDraw.Draw(pimg, "RGBA")
    cx, cy = S // 2, S // 2
    pd.ellipse([cx - 210, cy - 210, cx + 210, cy + 210], outline=(82, 52, 24, 230), width=16)
    pd.ellipse([cx - 175, cy - 175, cx + 175, cy + 175], outline=(232, 184, 78, 230), width=10)
    pd.ellipse([cx - 95, cy - 95, cx + 95, cy + 95], fill=(224, 174, 62, 210), outline=(76, 48, 22, 240), width=8)
    for deg in range(0, 360, 45):
        a = math.radians(deg)
        pd.line([(cx + math.cos(a) * 105, cy + math.sin(a) * 105), (cx + math.cos(a) * 165, cy + math.sin(a) * 165)], fill=(90, 56, 24, 220), width=8)
    plate_p = os.path.join(OUT_DIR, "tex_switch_plate.png")
    pimg.save(plate_p)
    return frame_p, plate_p


def make_mat(name, path, rough=0.85, metal=0.0, tint=(1, 1, 1, 1)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(path)
    tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return os.path.join(OUT_DIR, "tex_switch_frame.png"), os.path.join(OUT_DIR, "tex_switch_plate.png")


def build():
    frame_p, plate_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_frame = make_mat("mat_switch_frame", frame_p, rough=0.88, tint=(0.66, 0.50, 0.34, 1.0))
    mat_plate = make_mat("mat_switch_plate", plate_p, rough=0.65, metal=0.15, tint=(0.74, 0.58, 0.36, 1.0))

    # 1. Outer octagonal stone housing
    bm_f = bmesh.new()
    ret_f = bmesh.ops.create_cone(bm_f, cap_ends=True, cap_tris=False, segments=8, radius1=1.08, radius2=0.98, depth=0.14)
    bmesh.ops.transform(bm_f, matrix=Matrix.Translation((0.0, 0.0, 0.07)) @ Matrix.Rotation(math.pi / 8.0, 4, "Z"), verts=ret_f["verts"])
    uv_f = bm_f.loops.layers.uv.verify()
    for f in bm_f.faces:
        f.smooth = False
        f.material_index = 0
        for lp in f.loops:
            v = lp.vert.co
            lp[uv_f].uv = (v.x * 0.45 + 0.5, v.y * 0.45 + 0.5)
    m_f = bpy.data.meshes.new("Frame_mesh")
    bm_f.normal_update()
    bm_f.to_mesh(m_f)
    bm_f.free()
    m_f.materials.append(mat_frame)
    col.objects.link(bpy.data.objects.new("Frame", m_f))

    # 2. Inner pressure plate (centered at z=0.19 in Blender -> y=0.19 in Godot)
    bm_p = bmesh.new()
    ret_p = bmesh.ops.create_cone(bm_p, cap_ends=True, cap_tris=False, segments=8, radius1=0.78, radius2=0.72, depth=0.12)
    bmesh.ops.transform(bm_p, matrix=Matrix.Rotation(math.pi / 8.0, 4, "Z"), verts=ret_p["verts"])
    uv_p = bm_p.loops.layers.uv.verify()
    for f in bm_p.faces:
        f.smooth = False
        f.material_index = 0
        for lp in f.loops:
            v = lp.vert.co
            lp[uv_p].uv = (v.x / 1.56 + 0.5, v.y / 1.56 + 0.5)
    m_p = bpy.data.meshes.new("Plate_mesh")
    bm_p.normal_update()
    bm_p.to_mesh(m_p)
    bm_p.free()
    m_p.materials.append(mat_plate)
    plate_obj = bpy.data.objects.new("Plate", m_p)
    plate_obj.location = (0.0, 0.0, 0.19)
    col.objects.link(plate_obj)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "desert_pressure_switch.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "desert_pressure_switch.glb"), export_format="GLB", export_apply=True, export_yup=True)
    print("DONE desert_pressure_switch")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
