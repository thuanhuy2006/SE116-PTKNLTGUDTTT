"""
Tạo asset 3D: Desert Crypt Plinth (Trụ Đá Bệ Kho Báu Hầm Mộ Secret04)
Thư mục nguồn: assets/models/desert/desert_crypt_plinth/
Đầu ra: tex_crypt_sandstone.png, tex_crypt_gold.png, desert_crypt_plinth.blend, desert_crypt_plinth.glb
Quy ước: min_z = 0, rộng 4.0 x 4.0m (đế bậc 4.3m), đỉnh phẳng chính xác tại z = 5.00m để đặt Chest_S04!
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
    n1 = _noise(S, S, 28, 701)
    n2 = _noise(S, S, 6, 702)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = 0.74 + (n1 - 0.5) * 0.14 + (n2 - 0.5) * 0.06
    arr[..., 1] = 0.56 + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.05
    arr[..., 2] = 0.36 + (n1 - 0.5) * 0.08
    img = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(img, "RGBA")
    for ri, y0 in enumerate(range(0, S, 128)):
        off = 90 if ri % 2 else 0
        for x0 in range(-off, S + 170, 170):
            d.line([(x0 + 5, y0 + 5), (x0 + 165, y0 + 5)], fill=(246, 214, 156, 165), width=3)
            d.rectangle([x0, y0, x0 + 170, y0 + 4], fill=(74, 46, 24, 210))
            d.rectangle([x0, y0, x0 + 4, y0 + 128], fill=(74, 46, 24, 210))
    # Phù điêu chữ tượng hình băng giữa
    d.rectangle([0, 232, S, 276], fill=(125, 82, 42, 105))
    for x in range(16, S, 44):
        d.rectangle([x, 240, x + 22, 268], outline=(76, 48, 22, 195), width=3)
        d.line([(x + 11, 242), (x + 11, 266)], fill=(235, 192, 110, 160), width=2)
    img = img.filter(ImageFilter.SMOOTH_MORE)
    stone_p = os.path.join(OUT_DIR, "tex_crypt_sandstone.png")
    img.save(stone_p)

    # Vàng đồng cổ cho viền mũ cột & hoa văn bệ thờ
    gn = _noise(256, 256, 12, 703)
    garr = np.zeros((256, 256, 3), dtype=np.float32)
    garr[..., 0] = 0.80 + (gn - 0.5) * 0.14
    garr[..., 1] = 0.62 + (gn - 0.5) * 0.12
    garr[..., 2] = 0.25 + (gn - 0.5) * 0.08
    gimg = Image.fromarray(np.clip(garr * 255, 0, 255).astype(np.uint8), "RGB")
    gd = ImageDraw.Draw(gimg, "RGBA")
    for y in (48, 128, 208):
        gd.line([(0, y), (256, y)], fill=(92, 58, 18, 190), width=4)
    gold_p = os.path.join(OUT_DIR, "tex_crypt_gold.png")
    gimg.save(gold_p)
    return stone_p, gold_p


def make_mat(name, path, rough=0.88, metal=0.0, tint=(1, 1, 1, 1)):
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


def add_box(bm, center, size, bevel=0.05, mat_idx=0):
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
    return os.path.join(OUT_DIR, "tex_crypt_sandstone.png"), os.path.join(OUT_DIR, "tex_crypt_gold.png")


def build():
    stone_p, gold_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_crypt_sandstone", stone_p, rough=0.88, tint=(0.74, 0.56, 0.36, 1.0))
    mat_dark = make_mat("mat_crypt_dark", stone_p, rough=0.90, tint=(0.60, 0.44, 0.28, 1.0))
    mat_gold = make_mat("mat_crypt_gold", gold_p, rough=0.40, metal=0.68, tint=(0.80, 0.62, 0.25, 1.0))

    bm = bmesh.new()
    # Bệ chân bậc thang (z=0..0.7)
    add_box(bm, (0.0, 0.0, 0.20), (4.40, 4.40, 0.40), bevel=0.05, mat_idx=1)
    add_box(bm, (0.0, 0.0, 0.55), (4.10, 4.10, 0.30), bevel=0.05, mat_idx=0)
    # Thân chính giật cấp nhẹ (z=0.70..4.55)
    add_box(bm, (0.0, 0.0, 2.625), (3.70, 3.70, 3.85), bevel=0.06, mat_idx=0)
    # 4 trụ góc ốp nổi mặt trụ
    for sx in (-1.68, 1.68):
        for sy in (-1.68, 1.68):
            add_box(bm, (sx, sy, 2.65), (0.62, 0.62, 4.05), bevel=0.04, mat_idx=1)
    # Vòng chỉ vàng đồng trên cổ bệ thờ
    add_box(bm, (0.0, 0.0, 4.58), (3.92, 3.92, 0.18), bevel=0.02, mat_idx=2)
    # Mũ sàn đỉnh đúng z = 5.00m để đặt rương kho báu
    add_box(bm, (0.0, 0.0, 4.825), (4.15, 4.15, 0.35), bevel=0.04, mat_idx=0)

    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if az >= ax and az >= ay:
                lp[uv].uv = (v.x * 0.25 + 0.5, v.y * 0.25 + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * 0.25 + 0.5, v.z * 0.25 + 0.5)
            else:
                lp[uv].uv = (v.x * 0.25 + 0.5, v.z * 0.25 + 0.5)

    mesh = bpy.data.meshes.new("CryptPlinth_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for m in (mat_stone, mat_dark, mat_gold):
        mesh.materials.append(m)
    obj = bpy.data.objects.new("CryptPlinthMesh", mesh)
    col.objects.link(obj)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "desert_crypt_plinth.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "desert_crypt_plinth.glb"), export_format="GLB", export_apply=True, export_yup=True)
    print("DONE desert_crypt_plinth")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
