"""
Tạo asset 3D: Desert Hint Stone (Bia Đá Gợi Ý Tinh Linh Sa Mạc)
Thư mục nguồn: assets/models/desert/desert_hint_stone/
Đầu ra:
  - tex_hint_sandstone.png (512x512 hand-painted carved weathered sandstone + sand-dusted base)
  - tex_hint_rune.png      (512x512 stylized glowing turquoise spirit rune tablet + gold frame)
  - desert_hint_stone.blend, desert_hint_stone.glb
Quy ước: min_z = 0, rộng ~1.15m, cao ~1.75m, mặt trước hướng Blender +Y (Godot -Z).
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


def _noise_grid(h, w, scale, seed):
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    return np.asarray(Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize((w, h), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0


def generate_textures():
    S = 512
    n1 = _noise_grid(S, S, 24, 401)
    n2 = _noise_grid(S, S, 6, 402)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = 0.74 + (n1 - 0.5) * 0.14 + (n2 - 0.5) * 0.06
    arr[..., 1] = 0.57 + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.05
    arr[..., 2] = 0.38 + (n1 - 0.5) * 0.08
    img = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), mode="RGB")
    d = ImageDraw.Draw(img, "RGBA")
    # Các đường sớ đá & vết mẻ phong hóa
    for y in (96, 210, 340, 440):
        d.line([(0, y), (S, y)], fill=(86, 56, 30, 175), width=4)
        d.line([(0, y + 4), (S, y + 4)], fill=(244, 214, 158, 130), width=2)
    for pts in [[(80, 30), (105, 85), (92, 130)], [(380, 140), (355, 200), (370, 250)], [(160, 280), (190, 350)]]:
        d.line(pts, fill=(76, 48, 26, 175), width=3)
    img = img.filter(ImageFilter.SMOOTH_MORE)
    stone_p = os.path.join(OUT_DIR, "tex_hint_sandstone.png")
    img.save(stone_p)

    # 2. tex_hint_rune.png: bảng ngọc lục bảo phát sáng + viền đồng cổ + ký tự tinh linh
    rimg = Image.new("RGB", (S, S), (22, 76, 72))
    rn = _noise_grid(S, S, 16, 403)
    rarr = np.asarray(rimg, dtype=np.float32) / 255.0
    rarr[..., 1] += (rn - 0.5) * 0.16
    rarr[..., 2] += (rn - 0.5) * 0.14
    rimg = Image.fromarray(np.clip(rarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    rd = ImageDraw.Draw(rimg, "RGBA")
    # Viền vàng đồng cổ quanh bảng
    rd.rectangle([14, 14, S - 14, S - 14], outline=(215, 168, 72, 240), width=18)
    rd.rectangle([36, 36, S - 36, S - 36], outline=(58, 198, 176, 190), width=6)
    # Biểu tượng Cổ Thụ / Con Mắt Tinh Linh phát sáng ở giữa
    cx, cy = S // 2, S // 2
    glow_c = (110, 248, 215, 240)
    rd.ellipse([cx - 110, cy - 150, cx + 110, cy + 100], outline=glow_c, width=10)
    rd.polygon([(cx, cy - 115), (cx - 55, cy - 20), (cx, cy + 75), (cx + 55, cy - 20)], fill=(75, 232, 195, 110), outline=(185, 255, 238, 255), width=6)
    rd.ellipse([cx - 24, cy - 44, cx + 24, cy + 4], fill=(225, 255, 248, 255))
    # Gạch ký tự cổ phía dưới
    for yy in (cy + 120, cy + 158):
        rd.line([(cx - 88, yy), (cx - 22, yy)], fill=glow_c, width=8)
        rd.line([(cx + 22, yy), (cx + 88, yy)], fill=glow_c, width=8)
        rd.ellipse([cx - 8, yy - 8, cx + 8, yy + 8], fill=(220, 255, 245, 245))
    rune_p = os.path.join(OUT_DIR, "tex_hint_rune.png")
    rimg.save(rune_p)
    return stone_p, rune_p


def make_mat(name, img_path, roughness=0.86, metallic=0.0, tint=(1, 1, 1, 1), emit=0.0):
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
        return bev.get("verts", [])
    return vs


def box_uv(bm, scale=0.5):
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


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_hint_sandstone.png"),
        os.path.join(OUT_DIR, "tex_hint_rune.png"),
    )


def build():
    stone_p, rune_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_hint_sandstone", stone_p, roughness=0.88, tint=(0.74, 0.57, 0.38, 1.0))
    mat_rune = make_mat("mat_hint_rune", rune_p, roughness=0.35, tint=(0.35, 0.90, 0.78, 1.0), emit=1.1)

    bm = bmesh.new()
    # Đế đá lục giác 2 cấp
    for z0, z1, r0, r1 in [(0.0, 0.16, 0.60, 0.55), (0.16, 0.30, 0.48, 0.44)]:
        ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=r0, radius2=r1, depth=z1 - z0)
        vs = ret["verts"]
        bmesh.ops.transform(bm, matrix=Matrix.Translation((0.0, 0.0, (z0 + z1) * 0.5)), verts=vs)
        for f in {f for v in vs for f in v.link_faces}:
            f.material_index = 0

    # Thân bia thuôn đứng
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    for v in vs:
        t = v.co.z + 0.5
        taper = 1.0 - t * 0.18
        v.co.x *= 0.68 * taper
        v.co.y *= 0.42 * taper
        v.co.z = 0.28 + t * 1.24
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = 0
    bev = bmesh.ops.bevel(bm, geom=list({e for v in vs for e in v.link_edges}), offset=0.04, segments=1, affect="EDGES")
    for f in bev.get("faces", []):
        f.material_index = 0

    # Mái vươn + chóp nhọn kiểu obelisk trên đỉnh bia
    ret_top = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=4, radius1=0.42, radius2=0.02, depth=0.28)
    vs_top = ret_top["verts"]
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0.0, 0.0, 1.64)) @ Matrix.Rotation(math.pi * 0.25, 4, "Z"), verts=vs_top)
    for f in {f for v in vs_top for f in v.link_faces}:
        f.material_index = 0
    box_uv(bm, scale=0.55)

    m_body = bpy.data.meshes.new("SteleBody_mesh")
    bm.normal_update()
    bm.to_mesh(m_body)
    bm.free()
    m_body.materials.append(mat_stone)
    obj_body = bpy.data.objects.new("SteleBody", m_body)
    col.objects.link(obj_body)

    # Bảng chữ cổ phát sáng mặt trước & sau (UV planar fit 0..1)
    bm_tab = bmesh.new()
    for y_sgn in (-1.0, 1.0):
        add_box(bm_tab, (0.0, y_sgn * 0.18, 0.96), (0.44, 0.06, 0.80), bevel=0.01, mat_idx=0)
    uv = bm_tab.loops.layers.uv.verify()
    for f in bm_tab.faces:
        f.smooth = False
        f.material_index = 0
        for lp in f.loops:
            v = lp.vert.co
            lp[uv].uv = ((v.x / 0.44) + 0.5, (v.z - 0.56) / 0.80)
    m_tab = bpy.data.meshes.new("RuneTablet_mesh")
    bm_tab.normal_update()
    bm_tab.to_mesh(m_tab)
    bm_tab.free()
    m_tab.materials.append(mat_rune)
    obj_tab = bpy.data.objects.new("RuneTablet", m_tab)
    col.objects.link(obj_tab)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "desert_hint_stone.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "desert_hint_stone.glb"), export_format="GLB", export_apply=True, export_yup=True)
    print("DONE desert_hint_stone")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
