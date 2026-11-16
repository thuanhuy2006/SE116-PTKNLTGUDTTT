"""
Tạo asset 3D: Desert Lift Platform (Bệ Nâng Gió Đền Cổ Secret04)
Thư mục nguồn: assets/models/desert/desert_lift_platform/
Đầu ra: tex_lift_stone.png, tex_lift_rune.png, desert_lift_platform.blend, desert_lift_platform.glb
Quy ước: tâm đáy ở min_z = 0 (Godot min_y = 0), mặt trên phẳng tại z = 0.40m, rộng 3.0 x 3.0m.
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
    n1 = _noise(S, S, 24, 601)
    n2 = _noise(S, S, 6, 602)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = 0.72 + (n1 - 0.5) * 0.14 + (n2 - 0.5) * 0.06
    arr[..., 1] = 0.57 + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.05
    arr[..., 2] = 0.39 + (n1 - 0.5) * 0.08
    img = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(img, "RGBA")
    for k in (16, 48):
        d.rectangle([k, k, S - k, S - k], outline=(78, 50, 26, 200), width=5)
        d.rectangle([k + 4, k + 4, S - k - 4, S - k - 4], outline=(244, 214, 158, 130), width=2)
    img = img.filter(ImageFilter.SMOOTH_MORE)
    stone_p = os.path.join(OUT_DIR, "tex_lift_stone.png")
    img.save(stone_p)

    # Mặt rune gió xanh ngọc trên đỉnh bệ nâng
    timg = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), "RGB")
    td = ImageDraw.Draw(timg, "RGBA")
    cx, cy = S // 2, S // 2
    td.rectangle([20, 20, S - 20, S - 20], outline=(198, 152, 62, 235), width=18)
    td.rectangle([42, 42, S - 42, S - 42], outline=(68, 44, 22, 220), width=6)
    td.ellipse([cx - 145, cy - 145, cx + 145, cy + 145], outline=(72, 224, 212, 240), width=14)
    td.ellipse([cx - 95, cy - 95, cx + 95, cy + 95], fill=(32, 118, 115, 160), outline=(145, 250, 240, 250), width=8)
    for deg in range(0, 360, 45):
        a = math.radians(deg)
        td.line([(cx + math.cos(a) * 100, cy + math.sin(a) * 100), (cx + math.cos(a) * 185, cy + math.sin(a) * 185)], fill=(108, 238, 226, 225), width=9)
    top_p = os.path.join(OUT_DIR, "tex_lift_rune.png")
    timg.save(top_p)
    return stone_p, top_p


def make_mat(name, path, rough=0.85, metal=0.0, tint=(1, 1, 1, 1), emit=0.0):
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
    if emit > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tx.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def add_box(bm, center, size, bevel=0.04, mat_idx=0):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    bmesh.ops.transform(bm, matrix=Matrix.Translation(center) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)), verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx
    if bevel > 0.0:
        bev = bmesh.ops.bevel(bm, geom=list({e for v in vs for e in v.link_edges}), offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return os.path.join(OUT_DIR, "tex_lift_stone.png"), os.path.join(OUT_DIR, "tex_lift_rune.png")


def build():
    stone_p, top_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_lift_stone", stone_p, rough=0.88, tint=(0.72, 0.57, 0.39, 1.0))
    mat_top = make_mat("mat_lift_rune", top_p, rough=0.65, tint=(0.68, 0.72, 0.65, 1.0), emit=0.35)

    bm = bmesh.new()
    # Khung đỡ đáy vát gọn
    add_box(bm, (0.0, 0.0, 0.11), (2.72, 2.72, 0.22), bevel=0.04, mat_idx=0)
    # Mặt sàn chính 3.0 x 3.0m
    add_box(bm, (0.0, 0.0, 0.30), (3.00, 3.00, 0.20), bevel=0.04, mat_idx=0)
    # 4 gờ khóa đồng góc
    for sx in (-1.36, 1.36):
        for sy in (-1.36, 1.36):
            add_box(bm, (sx, sy, 0.33), (0.34, 0.34, 0.22), bevel=0.02, mat_idx=1)
    # Tấm mặt chạm rune gió phẳng phía trên
    add_box(bm, (0.0, 0.0, 0.41), (2.56, 2.56, 0.04), bevel=0.01, mat_idx=1)

    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if f.material_index == 1 and az >= ax and az >= ay:
                lp[uv].uv = (v.x / 2.6 + 0.5, v.y / 2.6 + 0.5)
            elif az >= ax and az >= ay:
                lp[uv].uv = (v.x * 0.33 + 0.5, v.y * 0.33 + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * 0.33 + 0.5, v.z * 0.33 + 0.5)
            else:
                lp[uv].uv = (v.x * 0.33 + 0.5, v.z * 0.33 + 0.5)

    mesh = bpy.data.meshes.new("PlatformMesh_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_stone)
    mesh.materials.append(mat_top)
    obj = bpy.data.objects.new("PlatformMesh", mesh)
    col.objects.link(obj)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "desert_lift_platform.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "desert_lift_platform.glb"), export_format="GLB", export_apply=True, export_yup=True)
    print("DONE desert_lift_platform")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
