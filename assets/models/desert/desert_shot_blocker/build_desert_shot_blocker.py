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
    rng = np.random.default_rng(301)

    # 1. tex_blocker_stone.png (512x512) - sandstone defense block with chisel marks & mortar grooves
    w, h = 512, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w, yy / h
    n1 = np.sin(u * 15.0 + np.cos(v * 11.0)) * 0.5 + 0.5
    n2 = rng.normal(0.0, 0.035, (h, w)).astype(np.float32)
    grad = np.clip(1.08 - 0.28 * v + 0.08 * n1 + n2, 0.0, 1.35)

    r = np.clip(188.0 * grad, 0, 255)
    g = np.clip(142.0 * grad, 0, 255)
    b = np.clip(92.0 * grad, 0, 255)

    # Stone block seams
    seam_rows = [96, 200, 312, 416]
    for sr in seam_rows:
        m = np.abs(yy - sr) < 4.5
        r[m], g[m], b[m] = 78.0, 56.0, 36.0
        mh = (yy - sr >= 4.5) & (yy - sr < 9.0)
        r[mh] = np.clip(r[mh] * 1.12, 0, 255)
        g[mh] = np.clip(g[mh] * 1.12, 0, 255)
        b[mh] = np.clip(b[mh] * 1.12, 0, 255)

    img = Image.fromarray(np.stack([r, g, b], axis=-1).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img)
    # Protective ward diamond motif in center
    cx, cy = 256, 256
    draw.polygon([(cx, cy - 58), (cx + 42, cy), (cx, cy + 58), (cx - 42, cy)], outline=(105, 72, 42), width=6)
    draw.polygon([(cx, cy - 36), (cx + 24, cy), (cx, cy + 36), (cx - 24, cy)], fill=(86, 172, 168), outline=(58, 122, 118))
    img.save(os.path.join(HERE, "tex_blocker_stone.png"))

    # 2. tex_blocker_bronze.png (256x256) - aged dark bronze armor trim
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    noise = rng.normal(0.0, 0.04, (h, w)).astype(np.float32)
    streak = np.sin((xx / w) * 30.0) * 0.04
    base = np.clip(0.95 + noise + streak - 0.12 * np.abs(yy / h - 0.5), 0.5, 1.2)
    br = np.clip(164.0 * base, 0, 255)
    bg = np.clip(126.0 * base, 0, 255)
    bb = np.clip(64.0 * base, 0, 255)
    patina = (np.sin(xx * 0.11) * np.cos(yy * 0.13)) > 0.68
    br[patina], bg[patina], bb[patina] = 78.0, 124.0, 108.0
    Image.fromarray(np.stack([br, bg, bb], axis=-1).astype(np.uint8), "RGB").save(
        os.path.join(HERE, "tex_blocker_bronze.png")
    )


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


def add_prism(bm, cx: float, cy: float, z0: float, z1: float, rx: float, ry: float, segs: int = 8, mat_idx: int = 0, bevel: float = 0.0):
    top_v = []
    bot_v = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs + math.pi / segs
        x = cx + math.cos(a) * rx
        y = cy + math.sin(a) * ry
        bot_v.append(bm.verts.new((x, y, z0)))
        top_v.append(bm.verts.new((x, y, z1)))
    new_faces = []
    new_faces.append(bm.faces.new(list(reversed(bot_v))))
    new_faces.append(bm.faces.new(top_v))
    for i in range(segs):
        j = (i + 1) % segs
        new_faces.append(bm.faces.new([bot_v[i], bot_v[j], top_v[j], top_v[i]]))
    for f in new_faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for f in new_faces for e in f.edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx


def build_model() -> None:
    tex_stone = os.path.join(HERE, "tex_blocker_stone.png")
    tex_bronze = os.path.join(HERE, "tex_blocker_bronze.png")
    if not os.path.exists(tex_stone) or not os.path.exists(tex_bronze):
        if HAS_PIL:
            generate_textures()
        else:
            subprocess.check_call(["python", __file__, "--textures"])

    clear_scene()
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_blocker_stone", tex_stone, metallic=0.0, roughness=0.86)
    mat_bronze = make_mat("mat_blocker_bronze", tex_bronze, metallic=0.65, roughness=0.45)

    # Target Godot dims: X = 1.10, Z = 1.10, Y = 2.40 (Z-up in Blender)
    bm = bmesh.new()
    # Stepped plinth base: total outer radius 0.55 => width 1.10 m
    add_prism(bm, 0.0, 0.0, 0.0, 0.28, 0.55, 0.55, segs=8, mat_idx=0, bevel=0.03)
    add_prism(bm, 0.0, 0.0, 0.28, 0.48, 0.48, 0.48, segs=8, mat_idx=0, bevel=0.02)
    # Bronze lower armor collar
    add_prism(bm, 0.0, 0.0, 0.48, 0.62, 0.45, 0.45, segs=8, mat_idx=1, bevel=0.015)
    # Main stout octagonal shield pillar shaft
    add_prism(bm, 0.0, 0.0, 0.62, 1.88, 0.42, 0.42, segs=8, mat_idx=0, bevel=0.025)
    # Mid bronze belt ring
    add_prism(bm, 0.0, 0.0, 1.22, 1.34, 0.45, 0.45, segs=8, mat_idx=1, bevel=0.015)
    # Upper bronze collar
    add_prism(bm, 0.0, 0.0, 1.88, 2.02, 0.47, 0.47, segs=8, mat_idx=1, bevel=0.015)
    # Broad capstone crown up to 2.40 m
    add_prism(bm, 0.0, 0.0, 2.02, 2.26, 0.52, 0.52, segs=8, mat_idx=0, bevel=0.025)
    add_prism(bm, 0.0, 0.0, 2.26, 2.40, 0.36, 0.36, segs=8, mat_idx=1, bevel=0.02)

    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if az >= ax and az >= ay:
                lp[uv].uv = (v.x * 0.7 + 0.5, v.y * 0.7 + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * 0.7 + 0.5, v.z * 0.42)
            else:
                lp[uv].uv = (v.x * 0.7 + 0.5, v.z * 0.42)

    mesh = bpy.data.meshes.new("BlockerBody_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_stone)
    mesh.materials.append(mat_bronze)
    col.objects.link(bpy.data.objects.new("BlockerBody", mesh))

    blend_path = os.path.join(HERE, "desert_shot_blocker.blend")
    glb_path = os.path.join(HERE, "desert_shot_blocker.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=False, export_apply=True)
    print("DONE desert_shot_blocker")


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
