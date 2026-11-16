import math
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))

try:
    import bpy
    import bmesh
    from mathutils import Matrix
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    import numpy as np
    from PIL import Image, ImageDraw
    HAS_PIL = True
except ImportError:
    HAS_PIL = False


def generate_textures() -> None:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")
    rng = np.random.default_rng(403)

    # 1. tex_windmill_wood.png (256x256) - desert cedar timber post
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    grain = np.sin((xx / w) * 32.0 + np.sin(yy / h * 8.0) * 1.4) * 0.08 + rng.normal(0.0, 0.03, (h, w))
    t = np.clip(0.95 + grain, 0.6, 1.25)
    Image.fromarray(np.stack([np.clip(148 * t, 0, 255), np.clip(98 * t, 0, 255), np.clip(54 * t, 0, 255)], axis=-1).astype(np.uint8), "RGB").save(
        os.path.join(HERE, "tex_windmill_wood.png")
    )

    # 2. tex_windmill_stone.png (256x256) - carved sandstone anchor socket base
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    st = np.clip(0.96 + np.sin(yy * 0.14) * 0.05 + rng.normal(0.0, 0.03, (h, w)), 0.6, 1.25)
    Image.fromarray(np.stack([np.clip(186 * st, 0, 255), np.clip(144 * st, 0, 255), np.clip(94 * st, 0, 255)], axis=-1).astype(np.uint8), "RGB").save(
        os.path.join(HERE, "tex_windmill_stone.png")
    )

    # 3. tex_windmill_sail.png (256x256) - sun-bleached canvas sailcloth with teal Fan emblem
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    weave = np.sin(xx * 0.4) * 0.03 + np.sin(yy * 0.4) * 0.03 + rng.normal(0.0, 0.02, (h, w))
    cl = np.clip(0.98 + weave, 0.72, 1.15)
    img_s = Image.fromarray(np.stack([np.clip(236 * cl, 0, 255), np.clip(218 * cl, 0, 255), np.clip(174 * cl, 0, 255)], axis=-1).astype(np.uint8), "RGB")
    ds = ImageDraw.Draw(img_s)
    # Turquoise trim stripe along outer edge & wind chevron
    ds.rectangle([0, 0, 255, 24], fill=(64, 186, 188))
    ds.rectangle([0, 232, 255, 255], fill=(64, 186, 188))
    ds.polygon([(128, 72), (176, 128), (128, 184), (80, 128)], outline=(54, 152, 156), width=5)
    img_s.save(os.path.join(HERE, "tex_windmill_sail.png"))


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, tex_path: str, roughness: float = 0.85):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(tex_path)
    bsdf.inputs["Roughness"].default_value = roughness
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_box(bm, mat_xform, size_xyz, bevel: float = 0.015, mat_idx: int = 0):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    scale_m = Matrix.Diagonal((size_xyz[0], size_xyz[1], size_xyz[2], 1.0))
    bmesh.ops.transform(bm, matrix=mat_xform @ scale_m, verts=verts)
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for v in verts for e in v.link_edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx


def auto_uv(bm, scale: float = 0.5) -> None:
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


def build_model() -> None:
    tex_w = os.path.join(HERE, "tex_windmill_wood.png")
    tex_st = os.path.join(HERE, "tex_windmill_stone.png")
    tex_sl = os.path.join(HERE, "tex_windmill_sail.png")
    if not all(os.path.exists(p) for p in [tex_w, tex_st, tex_sl]):
        if HAS_PIL:
            generate_textures()
        else:
            subprocess.check_call(["python", __file__, "--textures"])

    clear_scene()
    col = bpy.context.scene.collection
    mat_wood = make_mat("mat_windmill_wood", tex_w, roughness=0.88)
    mat_stone = make_mat("mat_windmill_stone", tex_st, roughness=0.88)
    mat_sail = make_mat("mat_windmill_sail", tex_sl, roughness=0.82)

    # 1. Stationary Post mesh (sandstone anchor collar + cedar beam up to z=3.30)
    bm_post = bmesh.new()
    add_box(bm_post, Matrix.Translation((0.0, 0.0, 0.22)), (0.96, 0.96, 0.44), bevel=0.04, mat_idx=1)
    add_box(bm_post, Matrix.Translation((0.0, 0.0, 0.56)), (0.70, 0.70, 0.24), bevel=0.03, mat_idx=1)
    add_box(bm_post, Matrix.Translation((0.0, 0.0, 1.92)), (0.40, 0.40, 2.60), bevel=0.02, mat_idx=0)
    add_box(bm_post, Matrix.Translation((0.0, -0.08, 3.00)), (0.48, 0.56, 0.48), bevel=0.02, mat_idx=1)
    bmesh.ops.recalc_face_normals(bm_post, faces=bm_post.faces)
    auto_uv(bm_post, 0.65)
    m_post = bpy.data.meshes.new("Post_mesh")
    bm_post.to_mesh(m_post)
    bm_post.free()
    m_post.materials.append(mat_wood)
    m_post.materials.append(mat_stone)
    col.objects.link(bpy.data.objects.new("Post", m_post))

    # 2. Separate spinning sail wheel centered at Blender (0, -0.34, 3.00) -> Godot (0, 3.00, +0.34)
    # Notice Blender -Y maps to Godot +Z! So center at (0, -0.34, 3.00) faces forward +Z toward viewer just like weapon_switch.gd!
    bm_spin = bmesh.new()
    # Axle drum
    ret_h = bmesh.ops.create_cone(bm_spin, cap_ends=True, cap_tris=False, segments=12, radius1=0.22, radius2=0.22, depth=0.34)
    bmesh.ops.transform(bm_spin, matrix=Matrix.Rotation(math.pi * 0.5, 4, "X"), verts=ret_h["verts"])
    for f in bm_spin.faces:
        f.material_index = 1

    # 4 spoked wooden arms + tapered angled canvas sail panels rotating around Godot Z (Blender Y)
    for k in range(4):
        ang = (math.pi * 0.5) * k
        rot_y = Matrix.Rotation(ang, 4, "Y")
        add_box(bm_spin, rot_y @ Matrix.Translation((0.0, 0.0, 0.78)), (0.10, 0.10, 1.48), bevel=0.01, mat_idx=0)
        # Angled wind-catching canvas sail blade mounted slightly off-center along each spoke
        blade_xf = rot_y @ Matrix.Translation((0.18, -0.04, 0.92)) @ Matrix.Rotation(0.24, 4, "Z")
        add_box(bm_spin, blade_xf, (0.44, 0.05, 1.12), bevel=0.01, mat_idx=2)

    bmesh.ops.recalc_face_normals(bm_spin, faces=bm_spin.faces)
    auto_uv(bm_spin, 0.75)
    m_spin = bpy.data.meshes.new("Spin_mesh")
    bm_spin.to_mesh(m_spin)
    bm_spin.free()
    m_spin.materials.append(mat_wood)
    m_spin.materials.append(mat_stone)
    m_spin.materials.append(mat_sail)
    spin_obj = bpy.data.objects.new("Spin", m_spin)
    spin_obj.location = (0.0, -0.34, 3.00)
    col.objects.link(spin_obj)

    blend_path = os.path.join(HERE, "desert_weapon_windmill.blend")
    glb_path = os.path.join(HERE, "desert_weapon_windmill.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=False, export_apply=True)
    print("DONE desert_weapon_windmill")


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
