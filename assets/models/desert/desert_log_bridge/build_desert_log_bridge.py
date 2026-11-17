"""
Tạo asset 3D: Desert Log Bridge (Cầu gỗ đơn giản gác hai dầm tròn sa mạc)
Thư mục nguồn: assets/models/desert/desert_log_bridge/
Cảm hứng: phong cách cầu gỗ tối giản của forest_v2 (_log_bridge) kết hợp mố đá sa thạch thấp và texture gỗ sa mạc vẽ tay.
Không có tháp dây cao, không dây cáp võng, không tấm ván gãy lủng lẳng.
Đầu ra:
  - tex_bridge_plank.png (512x512 ván gỗ cedar phơi nắng, thớ gỗ + mộng đinh)
  - tex_bridge_log.png (512x512 thân cây gỗ dầm tối màu + vân vòng cắt ngang đầu cọc)
  - tex_bridge_stone.png (512x512 đá sa thạch mố cầu hai đầu)
  - desert_log_bridge.blend, desert_log_bridge.glb
Kích thước chuẩn: ~3.96m (X rộng) x 0.44m (Y cao, min_y=0.0) x 9.00m (Z dài nhịp cầu).
"""
from __future__ import annotations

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

HERE = os.path.dirname(os.path.abspath(__file__))


def _noise_grid(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def generate_textures() -> tuple[str, str, str]:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")

    S = 512

    # 1. tex_bridge_plank.png: ván gỗ sa mạc phơi nắng sáng ấm (sớ gỗ ngang, rãnh khía & đinh tán)
    n1 = _noise_grid(S, S, 32, 811)
    n2 = _noise_grid(S, S, 6, 812)
    u = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]
    v = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]
    grain = np.sin(u * 26.0 * math.pi + n1 * 4.2 + np.sin(v * 8.0) * 0.9) * 0.5 + 0.5
    parr = np.zeros((S, S, 3), dtype=np.float32)
    parr[..., 0] = 0.65 + grain * 0.14 + (n2 - 0.5) * 0.06
    parr[..., 1] = 0.46 + grain * 0.11 + (n2 - 0.5) * 0.05
    parr[..., 2] = 0.27 + grain * 0.07 + (n2 - 0.5) * 0.04
    pimg = Image.fromarray(np.clip(parr * 255, 0, 255).astype(np.uint8), mode="RGB")
    pd = ImageDraw.Draw(pimg, "RGBA")
    for px in (64, 192, 320, 448):
        pd.line([(px, 0), (px, S)], fill=(76, 48, 25, 175), width=4)
        pd.line([(px + 4, 0), (px + 4, S)], fill=(208, 156, 102, 115), width=2)
    for nx in (44, 468):
        for ny in (96, 256, 416):
            pd.ellipse([nx - 7, ny - 7, nx + 7, ny + 7], fill=(58, 42, 30, 220))
    plank_p = os.path.join(HERE, "tex_bridge_plank.png")
    pimg.save(plank_p)

    # 2. tex_bridge_log.png: dầm gỗ tròn sẫm hơn & sần nhẹ (vỏ bóc sa mạc)
    ln1 = _noise_grid(S, S, 24, 813)
    ln2 = _noise_grid(S, S, 5, 814)
    lgrain = np.sin(u * 34.0 * math.pi + ln1 * 5.0) * 0.5 + 0.5
    larr = np.zeros((S, S, 3), dtype=np.float32)
    larr[..., 0] = 0.38 + lgrain * 0.10 + (ln2 - 0.5) * 0.05
    larr[..., 1] = 0.25 + lgrain * 0.08 + (ln2 - 0.5) * 0.04
    larr[..., 2] = 0.14 + lgrain * 0.05 + (ln2 - 0.5) * 0.03
    limg = Image.fromarray(np.clip(larr * 255, 0, 255).astype(np.uint8), mode="RGB")
    ld = ImageDraw.Draw(limg, "RGBA")
    for rx in range(48, S, 96):
        ld.line([(rx, 0), (rx + 10, S)], fill=(50, 32, 18, 165), width=5)
    log_p = os.path.join(HERE, "tex_bridge_log.png")
    limg.save(log_p)

    # 3. tex_bridge_stone.png: đá sa thạch ấm ghép mố bờ sông
    sn1 = _noise_grid(S, S, 28, 815)
    sn2 = _noise_grid(S, S, 6, 816)
    sarr = np.zeros((S, S, 3), dtype=np.float32)
    sarr[..., 0] = 0.78 + (sn1 - 0.5) * 0.10 + (sn2 - 0.5) * 0.05
    sarr[..., 1] = 0.61 + (sn1 - 0.5) * 0.09 + (sn2 - 0.5) * 0.04
    sarr[..., 2] = 0.39 + (sn1 - 0.5) * 0.07
    simg = Image.fromarray(np.clip(sarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(simg, "RGBA")
    for y0 in (128, 256, 384):
        sd.line([(0, y0), (S, y0)], fill=(96, 70, 42, 170), width=4)
        sd.line([(0, y0 + 3), (S, y0 + 3)], fill=(238, 206, 158, 110), width=2)
    for ri, y0 in enumerate(range(0, S, 128)):
        off = 85 if ri % 2 else 0
        for x0 in range(off, S, 170):
            sd.line([(x0, y0), (x0, y0 + 128)], fill=(96, 70, 42, 160), width=4)
    simg = simg.filter(ImageFilter.SMOOTH_MORE)
    stone_p = os.path.join(HERE, "tex_bridge_stone.png")
    simg.save(stone_p)

    return plank_p, log_p, stone_p


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, img_path: str, roughness: float = 0.86, tint=(1, 1, 1, 1)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path)
    tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def add_box(bm, mat_xf: Matrix, size: tuple[float, float, float], bevel: float = 0.015, mat_idx: int = 0):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    bmesh.ops.transform(bm, matrix=mat_xf @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)), verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for v in vs for e in v.link_edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx


def add_cylinder_y(bm, center: tuple[float, float, float], radius: float, length: float, segs: int = 10, mat_idx: int = 1):
    # Cylinder running along Blender Y axis
    xf = Matrix.Translation(center) @ Matrix.Rotation(math.pi * 0.5, 4, "X")
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius,
        radius2=radius,
        depth=length,
        matrix=xf,
    )
    vs = ret["verts"]
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx


def apply_box_uv(bm, scale: float = 0.42) -> None:
    uv = bm.loops.layers.uv.verify()
    bm.normal_update()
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


def build_model() -> None:
    if HAS_PIL:
        plank_p, log_p, stone_p = generate_textures()
    else:
        subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
        plank_p = os.path.join(HERE, "tex_bridge_plank.png")
        log_p = os.path.join(HERE, "tex_bridge_log.png")
        stone_p = os.path.join(HERE, "tex_bridge_stone.png")

    clear_scene()
    col = bpy.context.scene.collection

    mat_plank = make_mat("mat_bridge_plank", plank_p, roughness=0.84, tint=(0.66, 0.45, 0.25, 1.0))
    mat_log = make_mat("mat_bridge_log", log_p, roughness=0.88, tint=(0.45, 0.29, 0.16, 1.0))
    mat_stone = make_mat("mat_bridge_stone", stone_p, roughness=0.90, tint=(0.78, 0.62, 0.40, 1.0))

    # Mesh chuẩn dài 9.00 m dọc Blender Y (-4.50 .. +4.50 = Godot Z), rộng 3.96 m (-1.98 .. +1.98 = Godot X),
    # min_z = 0.00 trong Blender (= min_y = 0.00 trong Godot).
    bm = bmesh.new()

    # 1. Hai mố đá sa thạch thấp neo đầu cầu (z = 0.00 .. 0.20 m) + bậc dốc lên êm tại ±4.22 m
    for y_sgn in (-1.0, 1.0):
        # Đế mố chính đỡ hai dầm tròn & thanh đà dưới (rộng 4.02 m, dài 0.72 m, cao 0.19 m)
        add_box(bm, Matrix.Translation((0.0, y_sgn * 3.86, 0.095)), (4.02, 0.72, 0.19), bevel=0.025, mat_idx=2)
        # Bậc đệm đầu cầu thấp thoải cho Foxy chạy lên mượt (z = 0.00 .. 0.15 m)
        add_box(bm, Matrix.Translation((0.0, y_sgn * 4.30, 0.075)), (3.34, 0.40, 0.15), bevel=0.02, mat_idx=2)
        # Khối chèn đá mép ngoài giữ dầm tròn không lăn (nằm hẳn bên ngoài x = ±2.00 m, không cắt xuyên thân gỗ)
        for x_sgn in (-1.0, 1.0):
            add_box(bm, Matrix.Translation((x_sgn * 2.00, y_sgn * 3.88, 0.18)), (0.24, 0.50, 0.36), bevel=0.025, mat_idx=2)

    # 2. Hai thanh đà dọc bên dưới mặt ván (x = ±0.85 m, z = 0.06 .. 0.19 m, dài 8.10 m)
    for x_beam in (-0.85, 0.85):
        add_box(bm, Matrix.Translation((x_beam, 0.0, 0.125)), (0.24, 8.10, 0.13), bevel=0.015, mat_idx=1)

    # 3. Hai thân gỗ tròn dọc hai bên mép cầu như forest_v2 (x = ±1.72 m, z_center = 0.22 m, dài 8.84 m, r = 0.20 m)
    for x_log in (-1.72, 1.72):
        add_cylinder_y(bm, (x_log, 0.0, 0.22), radius=0.20, length=8.84, segs=10, mat_idx=1)

    # 4. 14 tấm ván gỗ trải đều theo trục cầu (z top ≈ 0.29 m, khít an toàn với chút lệch hữu cơ nhẹ)
    n_planks = 14
    span_deck = 7.90  # từ -3.95 .. +3.95
    for i in range(n_planks):
        t = (i + 0.5) / n_planks - 0.5
        py = t * span_deck
        yaw = math.sin(i * 1.7) * 0.014
        plen_x = 3.24 + 0.10 * math.sin(i * 2.3)
        pthick_y = 0.52
        pz_h = 0.12 + 0.012 * math.cos(i * 1.9)
        xf = Matrix.Translation((0.0, py, 0.18 + pz_h * 0.5)) @ Matrix.Rotation(yaw, 4, "Z")
        add_box(bm, xf, (plen_x, pthick_y, pz_h), bevel=0.018, mat_idx=0)

    apply_box_uv(bm, scale=0.42)

    mesh = bpy.data.meshes.new("DesertLogBridge_mesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_plank)
    mesh.materials.append(mat_log)
    mesh.materials.append(mat_stone)

    obj = bpy.data.objects.new("DesertLogBridge", mesh)
    col.objects.link(obj)

    blend_path = os.path.join(HERE, "desert_log_bridge.blend")
    glb_path = os.path.join(HERE, "desert_log_bridge.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=False, export_apply=True, export_yup=True)
    print("DONE desert_log_bridge ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
