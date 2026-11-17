"""
Tạo asset 3D: Desert Portal Goal (Cổng Dịch Chuyển Hoàn Thành Màn Đỉnh Kim Tự Tháp)
Thư mục nguồn: assets/models/desert/desert_portal_goal/
Đầu ra: tex_portal_stone.png, tex_portal_vortex.png, desert_portal_goal.blend, desert_portal_goal.glb
Cấu trúc:
  - PortalArch (bệ thờ bậc thang + 2 trụ chạm + vòng vòm khắc chữ mặt trời)
  - PortalCore (lõi xoáy ngọc lam phát sáng ở tâm cổng)
Quy ước: min_z = 0, rộng ~3.6m, cao ~4.0m.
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
    n1 = _noise(S, S, 24, 901)
    n2 = _noise(S, S, 6, 902)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = 0.76 + (n1 - 0.5) * 0.14 + (n2 - 0.5) * 0.06
    arr[..., 1] = 0.60 + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.05
    arr[..., 2] = 0.38 + (n1 - 0.5) * 0.08
    simg = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), "RGB")
    sd = ImageDraw.Draw(simg, "RGBA")
    for y in (128, 256, 384):
        sd.line([(0, y), (S, y)], fill=(82, 54, 26, 200), width=5)
        sd.line([(0, y + 4), (S, y + 4)], fill=(248, 218, 160, 140), width=2)
    sd.rectangle([0, 224, S, 252], fill=(208, 164, 58, 130))
    stone_p = os.path.join(OUT_DIR, "tex_portal_stone.png")
    simg.filter(ImageFilter.SMOOTH_MORE).save(stone_p)

    # Xoáy nước/năng lượng ngọc lam ốc đảo + ánh vàng mặt trời
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / (S * 0.5) - 1.0
    rr = np.sqrt(xx * xx + yy * yy)
    ang = np.arctan2(yy, xx)
    swirl = 0.5 + 0.5 * np.sin(rr * 16.0 - ang * 4.0)
    core = np.clip(1.0 - rr, 0.0, 1.0)
    varr = np.zeros((S, S, 3), dtype=np.float32)
    varr[..., 0] = np.clip(0.15 + 0.70 * (core ** 2) + 0.12 * swirl, 0.0, 1.0)
    varr[..., 1] = np.clip(0.72 + 0.25 * core + 0.14 * swirl, 0.0, 1.0)
    varr[..., 2] = np.clip(0.86 + 0.14 * core + 0.10 * swirl, 0.0, 1.0)
    vortex_p = os.path.join(OUT_DIR, "tex_portal_vortex.png")
    Image.fromarray((varr * 255).astype(np.uint8), "RGB").save(vortex_p)
    return stone_p, vortex_p


def make_mat(name, path, rough=0.86, metal=0.0, tint=(1, 1, 1, 1), emit=0.0):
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


def add_box(bm, mat_xf, size, bevel=0.04, mat_idx=0):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    bmesh.ops.transform(bm, matrix=mat_xf @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)), verts=vs)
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
    return os.path.join(OUT_DIR, "tex_portal_stone.png"), os.path.join(OUT_DIR, "tex_portal_vortex.png")


def build():
    stone_p, vortex_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_portal_stone", stone_p, rough=0.86, tint=(0.76, 0.60, 0.38, 1.0))
    mat_vortex = make_mat("mat_portal_vortex", vortex_p, rough=0.25, tint=(0.35, 0.90, 0.96, 1.0), emit=2.2)

    bm = bmesh.new()
    # Bệ thờ bậc thang 2 cấp
    add_box(bm, Matrix.Translation((0.0, 0.0, 0.14)), (3.80, 1.60, 0.28), bevel=0.04, mat_idx=0)
    add_box(bm, Matrix.Translation((0.0, 0.0, 0.38)), (3.30, 1.25, 0.20), bevel=0.04, mat_idx=0)
    # Vòng cổng vòm 12 đốt đứng trên bệ (tâm vòng ở z = 2.05)
    cz = 2.05
    ring_r = 1.48
    n_seg = 12
    for i in range(n_seg):
        a = (2.0 * math.pi * i) / n_seg
        px = math.cos(a) * ring_r
        pz = cz + math.sin(a) * ring_r
        if pz < 0.45:
            continue
        add_box(bm, Matrix.Translation((px, 0.0, pz)) @ Matrix.Rotation(-a + math.pi * 0.5, 4, "Y"), (0.88, 0.62, 0.50), bevel=0.04, mat_idx=0)
    # Hai trụ đá neo hai bên chân vòng
    for sgn in (-1.0, 1.0):
        add_box(bm, Matrix.Translation((sgn * 1.45, 0.0, 1.15)), (0.64, 0.78, 1.50), bevel=0.05, mat_idx=0)

    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if az >= ax and az >= ay:
                lp[uv].uv = (v.x * 0.35 + 0.5, v.y * 0.35 + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * 0.35 + 0.5, v.z * 0.35 + 0.5)
            else:
                lp[uv].uv = (v.x * 0.35 + 0.5, v.z * 0.35 + 0.5)

    m_arch = bpy.data.meshes.new("PortalArch_mesh")
    bm.normal_update()
    bm.to_mesh(m_arch)
    bm.free()
    m_arch.materials.append(mat_stone)
    col.objects.link(bpy.data.objects.new("PortalArch", m_arch))

    # Lõi cổng xoáy năng lượng
    bm_c = bmesh.new()
    ret_c = bmesh.ops.create_cone(bm_c, cap_ends=True, cap_tris=False, segments=24, radius1=1.34, radius2=1.34, depth=0.12)
    bmesh.ops.transform(bm_c, matrix=Matrix.Translation((0.0, 0.0, cz)) @ Matrix.Rotation(math.pi * 0.5, 4, "X"), verts=ret_c["verts"])
    uv_c = bm_c.loops.layers.uv.verify()
    for f in bm_c.faces:
        f.smooth = False
        f.material_index = 0
        for lp in f.loops:
            v = lp.vert.co
            lp[uv_c].uv = (v.x / 2.44 + 0.5, (v.z - cz) / 2.44 + 0.5)
    m_c = bpy.data.meshes.new("PortalCore_mesh")
    bm_c.normal_update()
    bm_c.to_mesh(m_c)
    bm_c.free()
    m_c.materials.append(mat_vortex)
    col.objects.link(bpy.data.objects.new("PortalCore", m_c))

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "desert_portal_goal.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "desert_portal_goal.glb"), export_format="GLB", export_apply=True, export_yup=True)
    print("DONE desert_portal_goal")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
