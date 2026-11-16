"""
Tạo asset 3D: Song Nam Water Wheel (Bánh Xe Nước Gỗ & Trụ Đá Sông Nam)
Thư mục nguồn: assets/models/desert/song_nam_water_wheel/
Đầu ra:
  - tex_river_stone.png (512x512 hand-painted riverbank masonry, damp moss/waterline gradient)
  - tex_desert_wood.png (512x512 hand-painted weathered timber planks + wood rings + lashing bands)
  - tex_forged_iron.png (256x256 dark forged iron hub bands & bolts)
  - song_nam_water_wheel.blend, song_nam_water_wheel.glb
Cấu trúc node trong .glb (khớp components/puzzle/water_wheel.gd):
  - Piers (2 trụ đá bờ sông + giá gỗ đỡ trục đứng yên)
  - Wheel (tâm trục ở (0, 0, 1.50) trong Blender -> (0, 1.50, 0) trong Godot; quay quanh trục Z)
Quy ước: min_z = 0, rộng ~2.90m, cao ~2.95m, quay quanh Godot Z (Blender -Y -> Wait: sau export_yup=True: Blender X->X, Z->Y, Y->-Z!).
CHÚ Ý TRỤC QUAY: water_wheel.gd gọi wheel.rotate_z(...), tức bánh xe quay trong mặt phẳng XY của Godot!
Mặt phẳng XY của Godot chính là mặt phẳng XZ trong Blender (X ngang, Z lên)!
Nên 2 trụ đỡ nằm ở phía trước/sau trục Y trong Blender (±0.98m trên Blender Y = ±0.98m trên Godot Z), còn vòng bánh xe nằm trên mặt phẳng XZ trong Blender!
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
    # 1. tex_river_stone.png: đá xây bờ sông ẩm nước ở dưới, sa thạch ấm ở trên
    n1 = _noise_grid(S, S, 24, 501)
    n2 = _noise_grid(S, S, 6, 502)
    yy = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]
    wet = np.clip((yy - 0.55) / 0.45, 0.0, 1.0)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = (0.72 - 0.24 * wet) + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.05
    arr[..., 1] = (0.56 - 0.14 * wet) + (n1 - 0.5) * 0.10 + (n2 - 0.5) * 0.05
    arr[..., 2] = (0.37 - 0.10 * wet) + (n1 - 0.5) * 0.08
    img = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), mode="RGB")
    d = ImageDraw.Draw(img, "RGBA")
    for ri, y0 in enumerate(range(0, S, 128)):
        off = 85 if ri % 2 else 0
        for x0 in range(-off, S + 170, 170):
            d.rectangle([x0 + 4, y0 + 4, x0 + 166, y0 + 124], outline=(232, 198, 148, 125), width=3)
            d.rectangle([x0, y0, x0 + 170, y0 + 4], fill=(68, 46, 26, 200))
            d.rectangle([x0, y0, x0 + 4, y0 + 128], fill=(68, 46, 26, 200))
    img = img.filter(ImageFilter.SMOOTH_MORE)
    stone_p = os.path.join(OUT_DIR, "tex_river_stone.png")
    img.save(stone_p)

    # 2. tex_desert_wood.png: ván gỗ phơi nắng + thớ gỗ vẽ tay + đinh chốt
    wn1 = _noise_grid(S, S, 32, 503)
    wn2 = _noise_grid(S, S, 4, 504)
    # Kéo giãn vân theo chiều dọc tạo thớ gỗ
    grain = np.sin(np.linspace(0, 26 * math.pi, S, dtype=np.float32)[None, :] + wn1 * 5.5) * 0.5 + 0.5
    warr = np.zeros((S, S, 3), dtype=np.float32)
    warr[..., 0] = 0.48 + grain * 0.14 + (wn2 - 0.5) * 0.06
    warr[..., 1] = 0.31 + grain * 0.10 + (wn2 - 0.5) * 0.05
    warr[..., 2] = 0.17 + grain * 0.06 + (wn2 - 0.5) * 0.04
    wimg = Image.fromarray(np.clip(warr * 255, 0, 255).astype(np.uint8), mode="RGB")
    wd = ImageDraw.Draw(wimg, "RGBA")
    for px in (0, 128, 256, 384):
        wd.line([(px, 0), (px, S)], fill=(52, 30, 14, 210), width=5)
        wd.line([(px + 5, 0), (px + 5, S)], fill=(190, 138, 86, 135), width=2)
    # Dây buộc / mộng gỗ ngang
    for py in (96, 256, 416):
        wd.rectangle([0, py - 8, S, py + 8], fill=(168, 136, 86, 150))
        wd.line([(0, py - 8), (S, py - 8)], fill=(65, 44, 22, 185), width=2)
    wood_p = os.path.join(OUT_DIR, "tex_desert_wood.png")
    wimg.save(wood_p)

    # 3. tex_forged_iron.png: sắt rèn đen có ánh cạnh thép
    I = 256
    in1 = _noise_grid(I, I, 8, 505)
    iarr = np.zeros((I, I, 3), dtype=np.float32)
    iarr[..., 0] = 0.24 + (in1 - 0.5) * 0.10
    iarr[..., 1] = 0.24 + (in1 - 0.5) * 0.10
    iarr[..., 2] = 0.27 + (in1 - 0.5) * 0.10
    iimg = Image.fromarray(np.clip(iarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    idraw = ImageDraw.Draw(iimg, "RGBA")
    for rx in range(24, I, 48):
        for ry in range(24, I, 48):
            idraw.ellipse([rx - 6, ry - 6, rx + 6, ry + 6], fill=(155, 162, 175, 220), outline=(30, 32, 36, 220))
    iron_p = os.path.join(OUT_DIR, "tex_forged_iron.png")
    iimg.save(iron_p)
    return stone_p, wood_p, iron_p


def make_mat(name, img_path, roughness=0.86, metallic=0.0, tint=(1, 1, 1, 1)):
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


def add_box(bm, mat_xf, size, bevel=0.02, mat_idx=0):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    bmesh.ops.transform(bm, matrix=mat_xf @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)), verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx
    if bevel > 0.0:
        bev = bmesh.ops.bevel(bm, geom=list({e for v in vs for e in v.link_edges}), offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx
        return bev.get("verts", [])
    return vs


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_river_stone.png"),
        os.path.join(OUT_DIR, "tex_desert_wood.png"),
        os.path.join(OUT_DIR, "tex_forged_iron.png"),
    )


def build():
    stone_p, wood_p, iron_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_river_stone", stone_p, roughness=0.90, tint=(0.68, 0.54, 0.38, 1.0))
    mat_wood = make_mat("mat_desert_wood", wood_p, roughness=0.84, tint=(0.52, 0.34, 0.19, 1.0))
    mat_iron = make_mat("mat_forged_iron", iron_p, roughness=0.42, metallic=0.75, tint=(0.25, 0.25, 0.28, 1.0))

    # 1. Piers (2 trụ đá bờ sông đứng 2 bên trục Y của Blender = trục Z của Godot)
    bm_p = bmesh.new()
    for y_sgn in (-1.0, 1.0):
        py = y_sgn * 0.92
        # Móng đá bậc thang
        add_box(bm_p, Matrix.Translation((0.0, py, 0.25)), (1.10, 0.60, 0.50), bevel=0.04, mat_idx=0)
        add_box(bm_p, Matrix.Translation((0.0, py, 0.90)), (0.84, 0.48, 0.85), bevel=0.03, mat_idx=0)
        # Chạc chữ A bằng gỗ đỡ ổ trục tại z = 1.50
        for x_sgn in (-1.0, 1.0):
            ang = x_sgn * 0.22
            add_box(bm_p, Matrix.Translation((x_sgn * 0.18, py, 1.38)) @ Matrix.Rotation(ang, 4, "Y"), (0.16, 0.20, 0.82), bevel=0.015, mat_idx=1)
        # Ổ đỡ trục bằng sắt rèn
        add_box(bm_p, Matrix.Translation((0.0, py, 1.52)), (0.38, 0.28, 0.32), bevel=0.02, mat_idx=2)
    box_uv(bm_p, scale=0.45)
    m_p = bpy.data.meshes.new("Piers_mesh")
    bm_p.normal_update()
    bm_p.to_mesh(m_p)
    bm_p.free()
    for m in (mat_stone, mat_wood, mat_iron):
        m_p.materials.append(m)
    obj_p = bpy.data.objects.new("Piers", m_p)
    col.objects.link(obj_p)

    # 2. Wheel (tâm đặt tại (0, 0, 1.50) để quay quanh Godot Z / Blender Y!)
    bm_w = bmesh.new()
    # Trục quay chính nằm dọc trục Y trong Blender (tức Z trong Godot)
    ret_ax = bmesh.ops.create_cone(bm_w, cap_ends=True, cap_tris=False, segments=10, radius1=0.22, radius2=0.22, depth=2.16)
    vs_ax = ret_ax["verts"]
    bmesh.ops.transform(bm_w, matrix=Matrix.Rotation(math.pi * 0.5, 4, "X"), verts=vs_ax)
    for f in {f for v in vs_ax for f in v.link_faces}:
        f.material_index = 1
    # Vòng sắt gia cố trục
    for y_ring in (-0.64, 0.0, 0.64):
        ret_ir = bmesh.ops.create_cone(bm_w, cap_ends=True, cap_tris=False, segments=10, radius1=0.26, radius2=0.26, depth=0.14)
        vs_ir = ret_ir["verts"]
        bmesh.ops.transform(bm_w, matrix=Matrix.Translation((0.0, y_ring, 0.0)) @ Matrix.Rotation(math.pi * 0.5, 4, "X"), verts=vs_ir)
        for f in {f for v in vs_ir for f in v.link_faces}:
            f.material_index = 2

    # Hai vành bánh xe bằng gỗ (12 đoạn lục/thập nhị giác) + 6 cặp nan hoa + 8 cánh gầu xúc nước
    n_seg = 12
    rim_r = 1.15
    seg_len = 2.0 * rim_r * math.sin(math.pi / n_seg) + 0.06
    for y_rim in (-0.52, 0.52):
        for i in range(n_seg):
            ang = (2.0 * math.pi * i) / n_seg
            rx = math.cos(ang) * rim_r
            rz = math.sin(ang) * rim_r
            xf = Matrix.Translation((rx, y_rim, rz)) @ Matrix.Rotation(-ang + math.pi * 0.5, 4, "Y")
            add_box(bm_w, xf, (seg_len, 0.14, 0.18), bevel=0.015, mat_idx=1)

    n_spokes = 8
    for i in range(n_spokes):
        ang = (2.0 * math.pi * i) / n_spokes
        # Nan hoa chạy xuyên tâm ở 2 vành
        for y_rim in (-0.52, 0.52):
            sx = math.cos(ang) * 0.62
            sz = math.sin(ang) * 0.62
            xf_s = Matrix.Translation((sx, y_rim, sz)) @ Matrix.Rotation(-ang, 4, "Y")
            add_box(bm_w, xf_s, (1.18, 0.10, 0.12), bevel=0.01, mat_idx=1)
        # Cánh gầu gỗ nằm ngang giữa 2 vành tại bán kính ngoài
        px = math.cos(ang) * 1.28
        pz = math.sin(ang) * 1.28
        xf_p = Matrix.Translation((px, 0.0, pz)) @ Matrix.Rotation(-ang + 0.18, 4, "Y")
        add_box(bm_w, xf_p, (0.38, 1.24, 0.09), bevel=0.01, mat_idx=1)
        # Thanh giằng sắt cố định cánh
        add_box(bm_w, Matrix.Translation((math.cos(ang) * 1.15, 0.0, math.sin(ang) * 1.15)) @ Matrix.Rotation(-ang, 4, "Y"), (0.10, 1.28, 0.10), bevel=0.01, mat_idx=2)

    box_uv(bm_w, scale=0.55)
    m_w = bpy.data.meshes.new("Wheel_mesh")
    bm_w.normal_update()
    bm_w.to_mesh(m_w)
    bm_w.free()
    for m in (mat_stone, mat_wood, mat_iron):
        m_w.materials.append(m)
    obj_w = bpy.data.objects.new("Wheel", m_w)
    obj_w.location = (0.0, 0.0, 1.50)
    col.objects.link(obj_w)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "song_nam_water_wheel.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "song_nam_water_wheel.glb"), export_format="GLB", export_apply=True, export_yup=True)
    print("DONE song_nam_water_wheel")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
