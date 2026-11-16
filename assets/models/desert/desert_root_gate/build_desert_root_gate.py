"""
Tạo asset 3D: Desert Root Gate (Cổng Phong Ấn Sa Thạch Cổ)
Thư mục nguồn: assets/models/desert/desert_root_gate/
Đầu ra:
  - tex_sandstone_gate.png (512x512 hand-painted sandstone blocks, cracks, chiseled bevels)
  - tex_bronze_seal.png    (512x512 hand-painted hammered bronze + glowing amber-gold scarab seal)
  - desert_root_gate.blend (nguồn mở sửa tay trong Blender)
  - desert_root_gate.glb   (mesh + UV + packed texture dùng cho Godot)
Cấu trúc node trong .glb:
  - Frame (PillarL, PillarR, Lintel, ScarfCrest) - đứng yên (hoặc gộp Bars tùy ý)
  - Bars  (Slab, SealMedallion, BronzeBands) - hạ xuống khi mở cổng
Quy ước: min_z = 0 (Godot min_y = 0), mặt trước hướng Blender +Y (Godot -Z), rộng ~3.8m, cao ~4.0m.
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
    img = Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def generate_textures():
    # 1. tex_sandstone_gate.png: đá sa thạch vàng ấm vẽ tay, đường rãnh vữa, vệt cát & vết nứt
    S = 512
    n1 = _noise_grid(S, S, 32, 101)
    n2 = _noise_grid(S, S, 8, 102)
    n3 = _noise_grid(S, S, 4, 103)
    base = np.zeros((S, S, 3), dtype=np.float32)
    base[..., 0] = 0.78 + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.06
    base[..., 1] = 0.59 + (n1 - 0.5) * 0.10 + (n2 - 0.5) * 0.05
    base[..., 2] = 0.37 + (n1 - 0.5) * 0.08 + (n3 - 0.5) * 0.04

    img = Image.fromarray(np.clip(base * 255, 0, 255).astype(np.uint8), mode="RGB")
    draw = ImageDraw.Draw(img, "RGBA")

    # Lát khối đá sa thạch (các hàng gạch so le kiểu Ai Cập + highlight cạnh trên + bóng vữa)
    rows = [0, 118, 240, 368, 512]
    offsets = [0, 95, 40, 155]
    for ri in range(len(rows) - 1):
        y0, y1 = rows[ri], rows[ri + 1]
        step_x = 170 if ri % 2 == 0 else 190
        xs = list(range(-offsets[ri % len(offsets)], S + step_x, step_x))
        for x0 in xs:
            bx0, bx1 = x0, x0 + step_x
            # Tông màu hơi khác nhau giữa từng viên đá
            shade = ((ri * 37 + x0 * 13) % 24) - 12
            tint = (max(0, min(255, 198 + shade)), max(0, min(255, 148 + shade)), max(0, min(255, 94 + shade // 2)), 48)
            draw.rectangle([bx0 + 6, y0 + 6, bx1 - 6, y1 - 6], fill=tint)
            # Highlight ánh sáng cạnh trên & trái kiểu hand-painted
            draw.line([(bx0 + 5, y0 + 5), (bx1 - 6, y0 + 5)], fill=(248, 218, 165, 175), width=4)
            draw.line([(bx0 + 5, y0 + 5), (bx0 + 5, y1 - 6)], fill=(238, 204, 148, 130), width=3)
            # Đổ bóng cạnh dưới & phải
            draw.line([(bx0 + 5, y1 - 5), (bx1 - 5, y1 - 5)], fill=(96, 62, 34, 160), width=4)
            draw.line([(bx1 - 5, y0 + 5), (bx1 - 5, y1 - 5)], fill=(110, 72, 40, 120), width=3)
            # Đường rãnh vữa tối giữa các khối đá
            draw.rectangle([bx0, y0, bx1, y0 + 3], fill=(78, 50, 28, 210))
            draw.rectangle([bx0, y0, bx0 + 3, y1], fill=(78, 50, 28, 210))

    # Vẽ dải hoa văn chạm khắc Ai Cập dọc băng giữa (cho xà ngang & viền trụ)
    draw.rectangle([0, 244, S, 278], fill=(138, 92, 48, 95))
    for gx in range(12, S, 36):
        draw.rectangle([gx, 250, gx + 20, 272], outline=(92, 58, 28, 190), width=3)
        draw.line([(gx + 10, 252), (gx + 10, 270)], fill=(235, 195, 120, 150), width=2)

    # Vết nứt phong hóa tự nhiên
    cracks = [
        [(62, 40), (84, 72), (76, 102), (98, 114)],
        [(310, 132), (328, 166), (355, 188)],
        [(188, 305), (205, 340), (195, 362)],
        [(418, 390), (402, 432), (426, 468)],
    ]
    for pts in cracks:
        draw.line(pts, fill=(72, 46, 25, 185), width=3)
        draw.line([(p[0] + 2, p[1] + 2) for p in pts], fill=(242, 210, 154, 110), width=1)

    img = img.filter(ImageFilter.SMOOTH_MORE)
    stone_path = os.path.join(OUT_DIR, "tex_sandstone_gate.png")
    img.save(stone_path)

    # 2. tex_bronze_seal.png: đồng thau rèn + phù hiệu Mặt Trời vàng phát ấm
    b_noise = _noise_grid(S, S, 16, 202)
    b_fine = _noise_grid(S, S, 4, 203)
    bronze = np.zeros((S, S, 3), dtype=np.float32)
    bronze[..., 0] = 0.56 + (b_noise - 0.5) * 0.14 + (b_fine - 0.5) * 0.06
    bronze[..., 1] = 0.40 + (b_noise - 0.5) * 0.12 + (b_fine - 0.5) * 0.05
    bronze[..., 2] = 0.20 + (b_noise - 0.5) * 0.08
    bimg = Image.fromarray(np.clip(bronze * 255, 0, 255).astype(np.uint8), mode="RGB")
    bdraw = ImageDraw.Draw(bimg, "RGBA")

    # Khung đồng thau + đinh tán góc
    bdraw.rectangle([16, 16, S - 16, S - 16], outline=(228, 182, 82, 210), width=12)
    bdraw.rectangle([32, 32, S - 32, S - 32], outline=(74, 46, 20, 220), width=6)
    for rx in (54, S - 54):
        for ry in (54, S - 54, S // 2):
            bdraw.ellipse([rx - 14, ry - 14, rx + 14, ry + 14], fill=(64, 40, 18, 220))
            bdraw.ellipse([rx - 10, ry - 10, rx + 10, ry + 10], fill=(236, 188, 78, 245))
            bdraw.arc([rx - 9, ry - 9, rx + 9, ry + 9], 200, 340, fill=(255, 240, 180, 230), width=3)

    # Vòng tròn phong ấn Mặt Trời ở tâm
    cx, cy = S // 2, S // 2
    bdraw.ellipse([cx - 150, cy - 150, cx + 150, cy + 150], outline=(245, 198, 72, 240), width=14)
    bdraw.ellipse([cx - 122, cy - 122, cx + 122, cy + 122], outline=(70, 42, 16, 220), width=8)
    for deg in range(0, 360, 30):
        ang = math.radians(deg)
        p1 = (cx + math.cos(ang) * 95, cy + math.sin(ang) * 95)
        p2 = (cx + math.cos(ang) * 144, cy + math.sin(ang) * 144)
        bdraw.line([p1, p2], fill=(255, 215, 92, 220), width=7)
    bdraw.ellipse([cx - 72, cy - 72, cx + 72, cy + 72], fill=(255, 192, 48, 255), outline=(110, 65, 20, 255), width=6)
    bdraw.ellipse([cx - 38, cy - 38, cx + 38, cy + 38], fill=(255, 238, 145, 255))

    bronze_path = os.path.join(OUT_DIR, "tex_bronze_seal.png")
    bimg.save(bronze_path)

    # 3. tex_bronze_band.png: dải đồng thau rèn thuần (không dính họa tiết đĩa tròn)
    band_img = Image.fromarray(np.clip(bronze * 255, 0, 255).astype(np.uint8), mode="RGB")
    band_draw = ImageDraw.Draw(band_img, "RGBA")
    band_draw.rectangle([0, 0, S, 24], fill=(228, 182, 82, 180))
    band_draw.rectangle([0, S - 24, S, S], fill=(64, 40, 18, 200))
    for rx in range(48, S, 96):
        for ry in (S // 2,):
            band_draw.ellipse([rx - 14, ry - 14, rx + 14, ry + 14], fill=(64, 40, 18, 210))
            band_draw.ellipse([rx - 10, ry - 10, rx + 10, ry + 10], fill=(236, 188, 78, 245))
    band_path = os.path.join(OUT_DIR, "tex_bronze_band.png")
    band_img.save(band_path)
    return stone_path, bronze_path, band_path


def make_textured_mat(name, img_path, roughness=0.86, metallic=0.0, tint=(1, 1, 1, 1), emit_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex_node = nt.nodes.new("ShaderNodeTexImage")
    tex_node.image = bpy.data.images.load(img_path)
    tex_node.image.pack()
    nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.25
    if emit_strength > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    nt.nodes.active = tex_node
    mat.diffuse_color = tint
    return mat


def box_uv_unwrap(bm, scale=0.35):
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            v = loop.vert.co
            if az >= ax and az >= ay:
                uv = (v.x * scale + 0.5, v.y * scale + 0.5)
            elif ax >= ay and ax >= az:
                uv = (v.y * scale + 0.5, v.z * scale + 0.5)
            else:
                uv = (v.x * scale + 0.5, v.z * scale + 0.5)
            loop[uv_layer].uv = uv


def planar_front_uv(bm, half_w, z_min, z_max):
    uv_layer = bm.loops.layers.uv.verify()
    dz = max(0.01, z_max - z_min)
    for f in bm.faces:
        f.smooth = False
        for loop in f.loops:
            v = loop.vert.co
            u = (v.x / max(0.01, half_w * 2.0)) + 0.5
            w = (v.z - z_min) / dz
            loop[uv_layer].uv = (u, w)


def add_bevel_box(bm, center, size, bevel=0.05, mat_idx=0):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    mat_xf = Matrix.Translation(center) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.transform(bm, matrix=mat_xf, verts=verts)
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for v in verts for e in v.link_edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx
        return bev.get("verts", [])
    return verts


def create_mesh_obj(name, bm, mats, parent_col):
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    parent_col.objects.link(obj)
    return obj


def ensure_textures():
    stone_p = os.path.join(OUT_DIR, "tex_sandstone_gate.png")
    bronze_p = os.path.join(OUT_DIR, "tex_bronze_seal.png")
    band_p = os.path.join(OUT_DIR, "tex_bronze_band.png")
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return stone_p, bronze_p, band_p


def build():
    stone_path, bronze_path, band_path = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    col = scene.collection

    mat_stone = make_textured_mat("mat_sandstone_gate", stone_path, roughness=0.88, metallic=0.0, tint=(0.78, 0.59, 0.37, 1.0))
    mat_stone_dark = make_textured_mat("mat_sandstone_dark", stone_path, roughness=0.90, metallic=0.0, tint=(0.62, 0.45, 0.28, 1.0))
    mat_bronze = make_textured_mat("mat_bronze_band", band_path, roughness=0.45, metallic=0.65, tint=(0.56, 0.40, 0.20, 1.0))
    mat_seal = make_textured_mat("mat_seal_emblem", bronze_path, roughness=0.35, metallic=0.4, tint=(0.95, 0.72, 0.22, 1.0), emit_strength=0.9)

    # Nhóm Frame (2 trụ obelisk vát + bệ chân + xà ngang có phù điêu đĩa mặt trời)
    bm_frame = bmesh.new()
    for sgn in (-1.0, 1.0):
        px = sgn * 1.62
        # Đế trụ bậc
        add_bevel_box(bm_frame, (px, 0.0, 0.20), (0.86, 0.88, 0.40), bevel=0.05, mat_idx=1)
        # Thân trụ chính hơi thuôn
        ret = bmesh.ops.create_cube(bm_frame, size=1.0)
        vs = ret["verts"]
        for v in vs:
            t = (v.co.z + 0.5)
            taper = 1.0 - t * 0.14
            v.co.x = px + v.co.x * 0.68 * taper
            v.co.y = v.co.y * 0.72 * taper
            v.co.z = 0.40 + t * 3.10
        for f in {f for v in vs for f in v.link_faces}:
            f.material_index = 0
        bev = bmesh.ops.bevel(bm_frame, geom=list({e for v in vs for e in v.link_edges}), offset=0.04, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = 0
        # Đầu trụ mở rộng đỡ xà
        add_bevel_box(bm_frame, (px, 0.0, 3.55), (0.80, 0.82, 0.26), bevel=0.04, mat_idx=1)

    # Xà ngang Ai Cập 2 tầng giật cấp + huy hiệu đĩa mặt trời có cánh ở tâm xà
    add_bevel_box(bm_frame, (0.0, 0.0, 3.74), (4.10, 0.82, 0.34), bevel=0.05, mat_idx=0)
    add_bevel_box(bm_frame, (0.0, 0.0, 3.96), (4.35, 0.92, 0.20), bevel=0.04, mat_idx=1)
    # Cánh đồng 2 bên mặt trước & sau xà
    for y_sgn in (-1.0, 1.0):
        add_bevel_box(bm_frame, (0.0, y_sgn * 0.42, 3.76), (1.30, 0.10, 0.22), bevel=0.02, mat_idx=2)
    box_uv_unwrap(bm_frame, scale=0.30)
    frame_obj = create_mesh_obj("Frame", bm_frame, [mat_stone, mat_stone_dark, mat_bronze], col)

    # Nhóm Bars (Tấm đá phong ấn + khung đai đồng + đĩa ấn phù điêu vàng trượt xuống khi mở)
    bars_empty = bpy.data.objects.new("Bars", None)
    col.objects.link(bars_empty)

    bm_slab = bmesh.new()
    # Thân tấm cửa đá chính giữa (khớp khít dưới xà ngang)
    add_bevel_box(bm_slab, (0.0, 0.0, 1.82), (2.58, 0.36, 3.60), bevel=0.05, mat_idx=0)
    # Gờ bậc khắc nổi chia 3 khung dọc trên cửa đá
    for kx in (-0.82, 0.0, 0.82):
        add_bevel_box(bm_slab, (kx, 0.0, 1.78), (0.18, 0.44, 3.18), bevel=0.02, mat_idx=1)
    # Đai đồng thau ngang trên/dưới
    for kz in (0.48, 3.12):
        add_bevel_box(bm_slab, (0.0, 0.0, kz), (2.60, 0.44, 0.22), bevel=0.02, mat_idx=2)
    box_uv_unwrap(bm_slab, scale=0.35)

    # Phù hiệu ấn tròn ở mặt trước & mặt sau tấm cửa (UV planar tròn khớp tex_bronze_seal.png)
    bm_seal = bmesh.new()
    for y_sgn in (-1.0, 1.0):
        ret_c = bmesh.ops.create_cone(bm_seal, cap_ends=True, cap_tris=False, segments=12, radius1=0.62, radius2=0.52, depth=0.14)
        vs_c = ret_c["verts"]
        rot = Matrix.Rotation(math.pi * 0.5 * (-y_sgn), 4, "X")
        bmesh.ops.transform(bm_seal, matrix=Matrix.Translation((0.0, y_sgn * 0.21, 1.86)) @ rot, verts=vs_c)
        for f in {f for v in vs_c for f in v.link_faces}:
            f.material_index = 0
    planar_front_uv(bm_seal, 0.62, 1.86 - 0.62, 1.86 + 0.62)

    slab_obj = create_mesh_obj("Slab", bm_slab, [mat_stone, mat_stone_dark, mat_bronze], col)
    seal_obj = create_mesh_obj("SealMedallion", bm_seal, [mat_seal], col)
    slab_obj.parent = bars_empty
    seal_obj.parent = bars_empty

    # Đảm bảo min_z = 0
    blend_path = os.path.join(OUT_DIR, "desert_root_gate.blend")
    glb_path = os.path.join(OUT_DIR, "desert_root_gate.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", export_apply=True, export_yup=True)
    print("DONE desert_root_gate ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
