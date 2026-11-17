import math
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))

try:
    import bpy
    import bmesh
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
    rng = np.random.default_rng(401)

    # 1. tex_plinth_sandstone.png (512x512) - radial sun-compass carved sandstone slab
    w, h = 512, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w - 0.5, yy / h - 0.5
    rad = np.sqrt(u * u + v * v)
    grain = np.sin(xx * 0.14 + np.cos(yy * 0.11) * 1.5) * 0.05 + rng.normal(0.0, 0.03, (h, w))
    tone = np.clip(1.02 - 0.16 * rad + grain, 0.62, 1.22)
    r = np.clip(198.0 * tone, 0, 255)
    g = np.clip(154.0 * tone, 0, 255)
    b = np.clip(98.0 * tone, 0, 255)
    img = Image.fromarray(np.stack([r, g, b], axis=-1).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img)
    cx, cy = 256, 256
    # Engraved concentric compass rings & 12 sun rays
    for rr in [74, 152, 214]:
        draw.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=(98, 70, 44), width=5)
    for k in range(12):
        a = (2.0 * math.pi * k) / 12.0
        x0, y0 = cx + math.cos(a) * 80, cy + math.sin(a) * 80
        x1, y1 = cx + math.cos(a) * 208, cy + math.sin(a) * 208
        draw.line([(x0, y0), (x1, y1)], fill=(104, 74, 46), width=4)
    # Central turquoise sun gem inlay
    draw.ellipse([cx - 40, cy - 40, cx + 40, cy + 40], fill=(78, 174, 168), outline=(52, 114, 110), width=4)
    img.save(os.path.join(HERE, "tex_plinth_sandstone.png"))

    # 2. tex_plinth_brass.png (256x256) - brushed antique bronze trim with rivets
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    base = np.clip(0.95 + np.sin(xx * 0.25) * 0.04 + rng.normal(0.0, 0.03, (h, w)), 0.65, 1.2)
    br = np.clip(174.0 * base, 0, 255)
    bg = np.clip(136.0 * base, 0, 255)
    bb = np.clip(68.0 * base, 0, 255)
    img_b = Image.fromarray(np.stack([br, bg, bb], axis=-1).astype(np.uint8), "RGB")
    db = ImageDraw.Draw(img_b)
    for rx in [32, 96, 160, 224]:
        db.ellipse([rx - 8, 120, rx + 8, 136], fill=(116, 86, 40))
    img_b.save(os.path.join(HERE, "tex_plinth_brass.png"))


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, tex_path: str, metallic: float = 0.0, roughness: float = 0.85):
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
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_cylinder_tier(bm, z0: float, z1: float, r_bot: float, r_top: float, segs: int = 12, mat_idx: int = 0):
    bot_v, top_v = [], []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs + math.pi / segs
        bot_v.append(bm.verts.new((math.cos(a) * r_bot, math.sin(a) * r_bot, z0)))
        top_v.append(bm.verts.new((math.cos(a) * r_top, math.sin(a) * r_top, z1)))
    faces = [bm.faces.new(list(reversed(bot_v))), bm.faces.new(top_v)]
    for i in range(segs):
        j = (i + 1) % segs
        faces.append(bm.faces.new([bot_v[i], bot_v[j], top_v[j], top_v[i]]))
    for f in faces:
        f.material_index = mat_idx


def build_model() -> None:
    tex_s = os.path.join(HERE, "tex_plinth_sandstone.png")
    tex_b = os.path.join(HERE, "tex_plinth_brass.png")
    if not os.path.exists(tex_s) or not os.path.exists(tex_b):
        if HAS_PIL:
            generate_textures()
        else:
            subprocess.check_call(["python", __file__, "--textures"])

    clear_scene()
    col = bpy.context.scene.collection
    mat_sand = make_mat("mat_plinth_sandstone", tex_s, metallic=0.0, roughness=0.86)
    mat_brass = make_mat("mat_plinth_brass", tex_b, metallic=0.62, roughness=0.42)

    # Low circular vault treasure plinth: outer r=1.48m (width ~2.96m), flat top at z=0.06m (matches Vault Plinth!)
    bm = bmesh.new()
    add_cylinder_tier(bm, -0.02, 0.03, 1.50, 1.44, segs=12, mat_idx=0)
    add_cylinder_tier(bm, 0.03, 0.055, 1.40, 1.38, segs=12, mat_idx=1)
    add_cylinder_tier(bm, 0.055, 0.065, 1.35, 1.32, segs=12, mat_idx=0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        for lp in f.loops:
            v = lp.vert.co
            if f.material_index == 1:
                ang = math.atan2(v.y, v.x) / (2.0 * math.pi) + 0.5
                lp[uv].uv = (ang * 3.0, (v.z - 0.03) * 16.0)
            else:
                lp[uv].uv = (v.x / 2.9 + 0.5, v.y / 2.9 + 0.5)

    mesh = bpy.data.meshes.new("PlinthMesh_mesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_sand)
    mesh.materials.append(mat_brass)
    col.objects.link(bpy.data.objects.new("PlinthMesh", mesh))

    blend_path = os.path.join(HERE, "desert_vault_plinth.blend")
    glb_path = os.path.join(HERE, "desert_vault_plinth.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=False, export_apply=True)
    print("DONE desert_vault_plinth")


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
