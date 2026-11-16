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
    rng = np.random.default_rng(405)

    # 1. tex_target_stone.png (256x256) - desert carved sandstone & timber post
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    grain = np.sin(xx * 0.16 + np.cos(yy * 0.12) * 1.4) * 0.06 + rng.normal(0.0, 0.035, (h, w))
    t = np.clip(0.95 + grain, 0.60, 1.24)
    Image.fromarray(np.stack([np.clip(174 * t, 0, 255), np.clip(132 * t, 0, 255), np.clip(88 * t, 0, 255)], axis=-1).astype(np.uint8), "RGB").save(
        os.path.join(HERE, "tex_target_stone.png")
    )

    # 2. tex_target_eye.png (256x256) - luminous arcane cyan bullseye crystal disc
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    rad = np.sqrt(((xx / w) - 0.5) ** 2 + ((yy / h) - 0.5) ** 2)
    glow = np.clip(1.18 - 0.7 * rad + rng.normal(0.0, 0.02, (h, w)), 0.7, 1.35)
    img_e = Image.fromarray(
        np.stack([np.clip(58 * glow, 0, 255), np.clip(218 * glow, 0, 255), np.clip(242 * glow, 0, 255)], axis=-1).astype(np.uint8),
        "RGB",
    )
    de = ImageDraw.Draw(img_e)
    de.ellipse([36, 36, 220, 220], outline=(18, 128, 152), width=10)
    de.ellipse([90, 90, 166, 166], fill=(224, 255, 255), outline=(42, 175, 200), width=6)
    img_e.save(os.path.join(HERE, "tex_target_eye.png"))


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


def build_model() -> None:
    tex_s = os.path.join(HERE, "tex_target_stone.png")
    tex_e = os.path.join(HERE, "tex_target_eye.png")
    if not os.path.exists(tex_s) or not os.path.exists(tex_e):
        if HAS_PIL:
            generate_textures()
        else:
            subprocess.check_call(["python", __file__, "--textures"])

    clear_scene()
    col = bpy.context.scene.collection
    mat_stone = make_mat("mat_target_stone", tex_s, metallic=0.0, roughness=0.86)
    mat_eye = make_mat("mat_target_eye", tex_e, metallic=0.1, roughness=0.30, emissive_strength=1.45)

    # Gun Target (WeaponSwitch Style.TARGET): flips backwards (-PI/2 X) when shot, height ~2.35m, disc center y=1.60m
    bm = bmesh.new()
    # Stepped plinth base & post
    add_box(bm, Matrix.Translation((0.0, 0.0, 0.12)), (0.72, 0.56, 0.24), bevel=0.03, mat_idx=0)
    add_box(bm, Matrix.Translation((0.0, 0.0, 0.65)), (0.28, 0.28, 0.90), bevel=0.02, mat_idx=0)

    # Outer octagonal stone shield backing at z=1.60m, facing front/back (Blender -Y/+Y)
    ret_ring = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=0.74, radius2=0.74, depth=0.26)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0.0, 0.0, 1.60)) @ Matrix.Rotation(math.pi * 0.5, 4, "X"), verts=ret_ring["verts"])
    for f in {f for v in ret_ring["verts"] for f in v.link_faces}:
        f.material_index = 0

    # Raised cyan bullseye eye crystal embedded both front & back (-Y and +Y) so always legible regardless of yaw
    ret_eye = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16, radius1=0.42, radius2=0.42, depth=0.32)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0.0, 0.0, 1.60)) @ Matrix.Rotation(math.pi * 0.5, 4, "X"), verts=ret_eye["verts"])
    for f in {f for v in ret_eye["verts"] for f in v.link_faces}:
        f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if f.material_index == 1:
                lp[uv].uv = (v.x / 0.86 + 0.5, (v.z - 1.60) / 0.86 + 0.5)
            elif az >= ax and az >= ay:
                lp[uv].uv = (v.x * 0.6 + 0.5, v.y * 0.6 + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * 0.6 + 0.5, v.z * 0.45)
            else:
                lp[uv].uv = (v.x * 0.6 + 0.5, v.z * 0.45)

    mesh = bpy.data.meshes.new("TargetMesh_mesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_stone)
    mesh.materials.append(mat_eye)
    col.objects.link(bpy.data.objects.new("TargetMesh", mesh))

    blend_path = os.path.join(HERE, "desert_weapon_target.blend")
    glb_path = os.path.join(HERE, "desert_weapon_target.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=False, export_apply=True)
    print("DONE desert_weapon_target")


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
