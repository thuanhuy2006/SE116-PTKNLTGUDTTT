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
    rng = np.random.default_rng(404)

    # 1. tex_stake_wood.png (256x256) - sturdy hammered desert oak peg
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    grain = np.sin((xx / w) * 34.0 + np.sin(yy / h * 9.0) * 1.4) * 0.08 + rng.normal(0.0, 0.03, (h, w))
    t = np.clip(0.94 + grain, 0.58, 1.22)
    Image.fromarray(np.stack([np.clip(144 * t, 0, 255), np.clip(92 * t, 0, 255), np.clip(50 * t, 0, 255)], axis=-1).astype(np.uint8), "RGB").save(
        os.path.join(HERE, "tex_stake_wood.png")
    )

    # 2. tex_stake_bronze.png (256x256) - crimson-copper striking anvil cap with warm amber impact rune
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    rad = np.sqrt(((xx / w) - 0.5) ** 2 + ((yy / h) - 0.5) ** 2)
    metal = np.clip(1.04 - 0.25 * rad + rng.normal(0.0, 0.03, (h, w)), 0.62, 1.22)
    img = Image.fromarray(
        np.stack([np.clip(208 * metal, 0, 255), np.clip(84 * metal, 0, 255), np.clip(48 * metal, 0, 255)], axis=-1).astype(np.uint8),
        "RGB",
    )
    draw = ImageDraw.Draw(img)
    # Concentric hammer target ring on anvil head
    draw.ellipse([54, 54, 202, 202], outline=(248, 198, 92), width=10)
    draw.ellipse([104, 104, 152, 152], fill=(252, 210, 108))
    img.save(os.path.join(HERE, "tex_stake_bronze.png"))


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, tex_path: str, metallic: float = 0.0, roughness: float = 0.82, emissive_strength: float = 0.0):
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


def add_cyl(bm, z0: float, z1: float, r0: float, r1: float, segs: int = 10, mat_idx: int = 0):
    bot, top = [], []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        bot.append(bm.verts.new((math.cos(a) * r0, math.sin(a) * r0, z0)))
        top.append(bm.verts.new((math.cos(a) * r1, math.sin(a) * r1, z1)))
    faces = [bm.faces.new(list(reversed(bot))), bm.faces.new(top)]
    for i in range(segs):
        j = (i + 1) % segs
        faces.append(bm.faces.new([bot[i], bot[j], top[j], top[i]]))
    for f in faces:
        f.material_index = mat_idx


def build_model() -> None:
    tex_w = os.path.join(HERE, "tex_stake_wood.png")
    tex_b = os.path.join(HERE, "tex_stake_bronze.png")
    if not os.path.exists(tex_w) or not os.path.exists(tex_b):
        if HAS_PIL:
            generate_textures()
        else:
            subprocess.check_call(["python", __file__, "--textures"])

    clear_scene()
    col = bpy.context.scene.collection
    mat_wood = make_mat("mat_stake_wood", tex_w, metallic=0.0, roughness=0.88)
    mat_bronze = make_mat("mat_stake_bronze", tex_b, metallic=0.45, roughness=0.42, emissive_strength=0.45)

    # Hammer Stake (WeaponSwitch Style.STAKE): ~0.92 x 1.72 x 0.92 m, sinks -0.9m into ground on hit
    bm = bmesh.new()
    # Heavy faceted wooden shaft (tapered slightly wider at bottom)
    add_cyl(bm, 0.0, 1.48, 0.42, 0.34, segs=10, mat_idx=0)
    # Reinforcement copper-bronze collar belt
    add_cyl(bm, 0.65, 0.79, 0.40, 0.40, segs=10, mat_idx=1)
    # Broad copper-crimson anvil impact head (1.48 .. 1.72 m)
    add_cyl(bm, 1.48, 1.66, 0.46, 0.46, segs=10, mat_idx=1)
    add_cyl(bm, 1.66, 1.74, 0.46, 0.36, segs=10, mat_idx=1)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        for lp in f.loops:
            v = lp.vert.co
            if f.material_index == 1 and abs(n.z) > 0.5:
                lp[uv].uv = (v.x * 0.95 + 0.5, v.y * 0.95 + 0.5)
            else:
                ang = math.atan2(v.y, v.x) / (2.0 * math.pi) + 0.5
                lp[uv].uv = (ang * 2.0, v.z * 0.58)

    mesh = bpy.data.meshes.new("StakeMesh_mesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_wood)
    mesh.materials.append(mat_bronze)
    col.objects.link(bpy.data.objects.new("StakeMesh", mesh))

    blend_path = os.path.join(HERE, "desert_weapon_stake.blend")
    glb_path = os.path.join(HERE, "desert_weapon_stake.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=False, export_apply=True)
    print("DONE desert_weapon_stake")


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
