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
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    # 1. tex_target_stone.png - carved sandstone base
    grain = np.sin(xx * 0.16 + np.cos(yy * 0.12) * 1.4) * 0.06 + rng.normal(0.0, 0.035, (h, w))
    t = np.clip(0.95 + grain, 0.65, 1.20)
    Image.fromarray(
        np.stack([np.clip(186 * t, 0, 255), np.clip(148 * t, 0, 255), np.clip(102 * t, 0, 255)], axis=-1).astype(np.uint8),
        "RGB",
    ).save(os.path.join(HERE, "tex_target_stone.png"))

    # 2. tex_target_wood.png - dark cedar timber stand with vertical wood grain & plank seams
    w_grain = np.sin(yy * 0.45 + np.sin(xx * 0.08) * 3.0) * 0.08 + rng.normal(0.0, 0.03, (h, w))
    plank_seam = ((yy % 64) < 3).astype(np.float32) * -0.22
    tw = np.clip(0.96 + w_grain + plank_seam, 0.55, 1.20)
    Image.fromarray(
        np.stack([np.clip(112 * tw, 0, 255), np.clip(74 * tw, 0, 255), np.clip(42 * tw, 0, 255)], axis=-1).astype(np.uint8),
        "RGB",
    ).save(os.path.join(HERE, "tex_target_wood.png"))

    # 3. tex_target_bronze.png - aged forged bronze hoop & brackets
    b_noise = rng.normal(0.0, 0.04, (h, w))
    tb = np.clip(0.95 + b_noise, 0.72, 1.18)
    Image.fromarray(
        np.stack([np.clip(175 * tb, 0, 255), np.clip(134 * tb, 0, 255), np.clip(62 * tb, 0, 255)], axis=-1).astype(np.uint8),
        "RGB",
    ).save(os.path.join(HERE, "tex_target_bronze.png"))

    # 4. tex_target_eye.png - realistic layered archery/gunnery bullseye (parchment, terracotta red, ochre, turquoise jewel center)
    img_e = Image.new("RGB", (w, h), (218, 198, 158))
    de = ImageDraw.Draw(img_e)
    # Outer parchment ring + dark stitch rim
    de.ellipse([6, 6, 250, 250], fill=(214, 192, 150), outline=(92, 62, 36), width=8)
    # Terracotta red outer ring
    de.ellipse([36, 36, 220, 220], fill=(168, 56, 38), outline=(112, 34, 24), width=4)
    # Warm ivory inner ring
    de.ellipse([70, 70, 186, 186], fill=(224, 206, 168), outline=(120, 88, 54), width=3)
    # Terracotta bullseye ring
    de.ellipse([98, 98, 158, 158], fill=(176, 58, 38), outline=(96, 32, 22), width=3)
    # Subtle bronze-framed turquoise center marker (readable gameplay bullseye without neon blowout)
    de.ellipse([114, 114, 142, 142], fill=(64, 178, 184), outline=(182, 140, 56), width=4)

    arr = np.array(img_e, dtype=np.float32)
    weathered = np.clip(1.0 + rng.normal(0.0, 0.035, (h, w, 1)), 0.85, 1.15)
    arr = np.clip(arr * weathered, 0, 255).astype(np.uint8)
    Image.fromarray(arr, "RGB").save(os.path.join(HERE, "tex_target_eye.png"))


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


def add_cylinder(bm, mat_xform, radius1: float, radius2: float, depth: float, segments: int = 16, mat_idx: int = 0):
    ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, radius1=radius1, radius2=radius2, depth=depth)
    verts = ret["verts"]
    bmesh.ops.transform(bm, matrix=mat_xform, verts=verts)
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    return faces


def build_model() -> None:
    tex_s = os.path.join(HERE, "tex_target_stone.png")
    tex_w = os.path.join(HERE, "tex_target_wood.png")
    tex_b = os.path.join(HERE, "tex_target_bronze.png")
    tex_e = os.path.join(HERE, "tex_target_eye.png")
    if HAS_PIL:
        generate_textures()
    elif not all(os.path.exists(p) for p in (tex_s, tex_w, tex_b, tex_e)):
        subprocess.check_call(["python", __file__, "--textures"])

    clear_scene()
    col = bpy.context.scene.collection
    mat_stone = make_mat("mat_target_stone", tex_s, metallic=0.0, roughness=0.88)
    mat_wood = make_mat("mat_target_wood", tex_w, metallic=0.0, roughness=0.82)
    mat_bronze = make_mat("mat_target_bronze", tex_b, metallic=0.62, roughness=0.44)
    mat_eye = make_mat("mat_target_eye", tex_e, metallic=0.05, roughness=0.78, emissive_strength=0.18)

    # Realistic Desert A-Frame Timber & Carved Sandstone Gunnery Target (total height ~2.34m, target center z=1.54m)
    bm = bmesh.new()

    # 1. Stepped carved sandstone foundation blocks (mat_stone = 0)
    add_box(bm, Matrix.Translation((0.0, 0.0, 0.08)), (1.16, 0.88, 0.16), bevel=0.025, mat_idx=0)
    add_box(bm, Matrix.Translation((0.0, 0.02, 0.20)), (0.96, 0.68, 0.10), bevel=0.02, mat_idx=0)

    # 2. Dark cedar A-frame front posts + crossbars + rear tripod brace (mat_wood = 1)
    for sgn in (-1.0, 1.0):
        # Angled front legs converging slightly toward top
        leg_xf = Matrix.Translation((sgn * 0.34, -0.02, 0.98)) @ Matrix.Rotation(sgn * -0.14, 4, "Y")
        add_box(bm, leg_xf, (0.13, 0.13, 1.62), bevel=0.015, mat_idx=1)
        # Bronze foot brackets anchoring legs into sandstone base
        add_box(bm, Matrix.Translation((sgn * 0.43, -0.02, 0.31)), (0.17, 0.17, 0.12), bevel=0.01, mat_idx=2)

    # Horizontal lower & upper timber crossbars
    add_box(bm, Matrix.Translation((0.0, -0.02, 0.62)), (0.86, 0.11, 0.11), bevel=0.012, mat_idx=1)
    add_box(bm, Matrix.Translation((0.0, -0.02, 1.18)), (0.72, 0.12, 0.12), bevel=0.012, mat_idx=1)

    # Rear diagonal support strut bracing the target back into the rear sandstone block
    rear_xf = Matrix.Translation((0.0, 0.18, 0.86)) @ Matrix.Rotation(-0.34, 4, "X")
    add_box(bm, rear_xf, (0.14, 0.12, 1.38), bevel=0.015, mat_idx=1)
    add_box(bm, Matrix.Translation((0.0, 0.34, 0.30)), (0.18, 0.18, 0.12), bevel=0.01, mat_idx=2)

    # 3. Circular timber backing drum + bronze rim hoop (center z=1.56m, facing -Y/+Y)
    rot_face = Matrix.Rotation(math.pi * 0.5, 4, "X")
    add_cylinder(bm, Matrix.Translation((0.0, -0.02, 1.56)) @ rot_face, 0.72, 0.72, 0.16, segments=16, mat_idx=1)
    add_cylinder(bm, Matrix.Translation((0.0, -0.02, 1.56)) @ rot_face, 0.76, 0.76, 0.10, segments=16, mat_idx=2)

    # Four forged bronze bolt brackets clamping target disc to A-frame
    for ang_deg in (45, 135, 225, 315):
        ar = math.radians(ang_deg)
        bx = 0.68 * math.cos(ar)
        bz = 1.56 + 0.68 * math.sin(ar)
        add_box(bm, Matrix.Translation((bx, -0.02, bz)) @ Matrix.Rotation(ar, 4, "Y"), (0.12, 0.18, 0.08), bevel=0.01, mat_idx=2)

    # 4. Target bullseye faces (slightly proud front & back so readable from any angle, mat_eye = 3)
    add_cylinder(bm, Matrix.Translation((0.0, -0.02, 1.56)) @ rot_face, 0.64, 0.64, 0.19, segments=20, mat_idx=3)
    # Raised central bronze-ringed turquoise boss
    add_cylinder(bm, Matrix.Translation((0.0, -0.02, 1.56)) @ rot_face, 0.11, 0.09, 0.23, segments=12, mat_idx=2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if f.material_index == 3:
                lp[uv].uv = (v.x / 1.30 + 0.5, (v.z - 1.56) / 1.30 + 0.5)
            elif az >= ax and az >= ay:
                lp[uv].uv = (v.x * 0.7 + 0.5, v.y * 0.7 + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * 0.7 + 0.5, v.z * 0.6)
            else:
                lp[uv].uv = (v.x * 0.7 + 0.5, v.z * 0.6)

    mesh = bpy.data.meshes.new("TargetMesh_mesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_stone)
    mesh.materials.append(mat_wood)
    mesh.materials.append(mat_bronze)
    mesh.materials.append(mat_eye)
    col.objects.link(bpy.data.objects.new("TargetMesh", mesh))

    blend_path = os.path.join(HERE, "desert_weapon_target.blend")
    glb_path = os.path.join(HERE, "desert_weapon_target.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=False, export_apply=True)
    print("DONE desert_weapon_target (realistic A-frame stand)")


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
