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
    rng = np.random.default_rng(305)

    # 1. tex_wboulder_stone.png (512x512) - heavy dark desert basalt stone
    w, h = 512, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w, yy / h
    mot = np.sin(u * 18.0 + v * 13.0) * 0.08 + rng.normal(0.0, 0.035, (h, w))
    val = np.clip(0.95 + mot, 0.55, 1.28)
    r = np.clip(142.0 * val, 0, 255)
    g = np.clip(122.0 * val, 0, 255)
    b = np.clip(98.0 * val, 0, 255)
    img = Image.fromarray(np.stack([r, g, b], axis=-1).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img)
    draw.line([(60, 80), (210, 175), (420, 110)], fill=(70, 56, 44), width=5)
    draw.line([(80, 390), (290, 330), (460, 415)], fill=(70, 56, 44), width=5)
    img.save(os.path.join(HERE, "tex_wboulder_stone.png"))

    # 2. tex_wboulder_crest.png (256x256) - luminous jade-cyan wind seal straps
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    band = np.clip(1.0 + np.sin(xx * 0.25) * 0.08 + rng.normal(0.0, 0.02, (h, w)), 0.7, 1.25)
    rr = np.clip(64.0 * band, 0, 255)
    rg = np.clip(218.0 * band, 0, 255)
    rb = np.clip(226.0 * band, 0, 255)
    img_c = Image.fromarray(np.stack([rr, rg, rb], axis=-1).astype(np.uint8), "RGB")
    d2 = ImageDraw.Draw(img_c)
    for cx in [32, 96, 160, 224]:
        # Stylized wind-spiral chevrons
        d2.line([(cx - 18, 128), (cx, 100), (cx + 18, 128)], fill=(220, 255, 250), width=5)
        d2.line([(cx - 12, 148), (cx, 124), (cx + 12, 148)], fill=(220, 255, 250), width=4)
    img_c.save(os.path.join(HERE, "tex_wboulder_crest.png"))


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, tex_path: str, metallic: float = 0.0, roughness: float = 0.85, emissive_strength: float = 0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(tex_path)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if emissive_strength > 0.0:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emissive_strength
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def build_model() -> None:
    tex_stone = os.path.join(HERE, "tex_wboulder_stone.png")
    tex_crest = os.path.join(HERE, "tex_wboulder_crest.png")
    if not os.path.exists(tex_stone) or not os.path.exists(tex_crest):
        if HAS_PIL:
            generate_textures()
        else:
            subprocess.check_call(["python", __file__, "--textures"])

    clear_scene()
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_wboulder_stone", tex_stone, metallic=0.0, roughness=0.88)
    mat_crest = make_mat("mat_wboulder_crest", tex_crest, metallic=0.2, roughness=0.35, emissive_strength=1.15)

    # Centered at (0, 0, 0) with radius 0.90m (placed inside Visual at y=0.90m in WeaponPushBoulder)
    bm = bmesh.new()
    ret_s = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.89)
    for v in ret_s["verts"]:
        f_jit = 1.0 + 0.04 * math.cos(v.co.x * 7.0) * math.sin(v.co.y * 5.0 + v.co.z * 6.0)
        v.co *= f_jit
    for f in bm.faces:
        f.material_index = 0

    # Crossed orthogonal glowing wind-seal straps (matching WeaponPushBoulder crossed-band look)
    ret_b1 = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16, radius1=0.92, radius2=0.92, depth=0.19)
    bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.pi * 0.5, 4, "X"), verts=ret_b1["verts"])
    for f in {f for v in ret_b1["verts"] for f in v.link_faces}:
        f.material_index = 1

    ret_b2 = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16, radius1=0.92, radius2=0.92, depth=0.19)
    bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.pi * 0.5, 4, "Y"), verts=ret_b2["verts"])
    for f in {f for v in ret_b2["verts"] for f in v.link_faces}:
        f.material_index = 1

    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if f.material_index == 1:
                ang = math.atan2(v.z + v.y, v.x + v.z * 0.3) / (2.0 * math.pi) + 0.5
                lp[uv].uv = (ang * 2.0, (v.y + v.x) * 1.4 + 0.5)
            elif az >= ax and az >= ay:
                lp[uv].uv = (v.x * 0.52 + 0.5, v.y * 0.52 + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * 0.52 + 0.5, v.z * 0.52 + 0.5)
            else:
                lp[uv].uv = (v.x * 0.52 + 0.5, v.z * 0.52 + 0.5)

    mesh = bpy.data.meshes.new("WeaponBoulderOrb_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_stone)
    mesh.materials.append(mat_crest)
    col.objects.link(bpy.data.objects.new("WeaponBoulderOrb", mesh))

    blend_path = os.path.join(HERE, "desert_weapon_push_boulder.blend")
    glb_path = os.path.join(HERE, "desert_weapon_push_boulder.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=False, export_apply=True)
    print("DONE desert_weapon_push_boulder")


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
