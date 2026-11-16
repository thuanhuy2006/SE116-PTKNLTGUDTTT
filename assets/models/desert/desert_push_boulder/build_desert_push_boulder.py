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
    rng = np.random.default_rng(304)

    # 1. tex_boulder_rock.png (512x512) - carved sandstone-granite boulder
    w, h = 512, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w, yy / h
    mot = np.sin(u * 14.0 + np.cos(v * 17.0)) * 0.08 + np.cos(u * 23.0 - v * 19.0) * 0.06
    grain = rng.normal(0.0, 0.035, (h, w)).astype(np.float32)
    val = np.clip(0.98 + mot + grain, 0.55, 1.32)

    r = np.clip(170.0 * val, 0, 255)
    g = np.clip(134.0 * val, 0, 255)
    b = np.clip(94.0 * val, 0, 255)
    img = Image.fromarray(np.stack([r, g, b], axis=-1).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img)
    # Carved ancient cracks
    draw.line([(40, 120), (180, 195), (310, 150)], fill=(86, 62, 42), width=5)
    draw.line([(210, 320), (350, 390), (470, 340)], fill=(82, 58, 38), width=5)
    img.save(os.path.join(HERE, "tex_boulder_rock.png"))

    # 2. tex_boulder_rune.png (256x256) - glowing cyan/turquoise ancient rune belt
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    band = np.clip(1.0 - np.abs(yy / h - 0.5) * 0.65 + rng.normal(0.0, 0.02, (h, w)), 0.6, 1.25)
    rr = np.clip(80.0 * band, 0, 255)
    rg = np.clip(222.0 * band, 0, 255)
    rb = np.clip(236.0 * band, 0, 255)
    img_r = Image.fromarray(np.stack([rr, rg, rb], axis=-1).astype(np.uint8), "RGB")
    d2 = ImageDraw.Draw(img_r)
    for cx in [32, 96, 160, 224]:
        d2.polygon([(cx, 96), (cx + 16, 128), (cx, 160), (cx - 16, 128)], fill=(210, 255, 255), outline=(40, 150, 170))
    img_r.save(os.path.join(HERE, "tex_boulder_rune.png"))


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
    tex_rock = os.path.join(HERE, "tex_boulder_rock.png")
    tex_rune = os.path.join(HERE, "tex_boulder_rune.png")
    if not os.path.exists(tex_rock) or not os.path.exists(tex_rune):
        if HAS_PIL:
            generate_textures()
        else:
            subprocess.check_call(["python", __file__, "--textures"])

    clear_scene()
    col = bpy.context.scene.collection

    mat_rock = make_mat("mat_boulder_rock", tex_rock, metallic=0.0, roughness=0.88)
    mat_rune = make_mat("mat_boulder_rune", tex_rune, metallic=0.1, roughness=0.35, emissive_strength=1.1)

    # Centered at (0, 0, 0) with radius 0.90m (placed inside Visual at y=0.90m in PushBoulder)
    bm = bmesh.new()
    ret_s = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.89)
    for v in ret_s["verts"]:
        # Slight low-poly chiseled perturbation while preserving ~0.90m silhouette
        f_jit = 1.0 + 0.035 * math.sin(v.co.x * 6.0 + v.co.y * 5.0) * math.cos(v.co.z * 6.0)
        v.co *= f_jit
    for f in bm.faces:
        f.material_index = 0

    # Equatorial glowing rune ring + 4 cardinal keystone bosses
    ret_ring = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16, radius1=0.92, radius2=0.92, depth=0.20)
    bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.pi * 0.5, 4, "X"), verts=ret_ring["verts"])
    ring_faces = {f for v in ret_ring["verts"] for f in v.link_faces}
    for f in ring_faces:
        f.material_index = 1

    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if f.material_index == 1:
                ang = math.atan2(v.z, v.x) / (2.0 * math.pi) + 0.5
                lp[uv].uv = (ang * 2.0, v.y * 2.5 + 0.5)
            elif az >= ax and az >= ay:
                lp[uv].uv = (v.x * 0.52 + 0.5, v.y * 0.52 + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * 0.52 + 0.5, v.z * 0.52 + 0.5)
            else:
                lp[uv].uv = (v.x * 0.52 + 0.5, v.z * 0.52 + 0.5)

    mesh = bpy.data.meshes.new("BoulderOrb_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_rock)
    mesh.materials.append(mat_rune)
    col.objects.link(bpy.data.objects.new("BoulderOrb", mesh))

    blend_path = os.path.join(HERE, "desert_push_boulder.blend")
    glb_path = os.path.join(HERE, "desert_push_boulder.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=False, export_apply=True)
    print("DONE desert_push_boulder")


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
