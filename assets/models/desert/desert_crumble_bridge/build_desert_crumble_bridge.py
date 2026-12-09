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
    rng = np.random.default_rng(302)

    # 1. tex_crumble_wood.png (512x512) - dry bleached sun-cracked desert timber planks
    w, h = 512, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w, yy / h
    grain = np.sin(u * 48.0 + np.sin(v * 9.0) * 1.6) * 0.08 + rng.normal(0.0, 0.03, (h, w))
    grad = np.clip(0.98 + grain - 0.10 * np.abs(u - 0.5), 0.55, 1.25)

    r = np.clip(164.0 * grad, 0, 255)
    g = np.clip(112.0 * grad, 0, 255)
    b = np.clip(64.0 * grad, 0, 255)

    # Nail holes and crack streaks
    img = Image.fromarray(np.stack([r, g, b], axis=-1).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img)
    for cx in [72, 190, 325, 440]:
        draw.line([(cx, 0), (cx + 12, 220)], fill=(78, 52, 28), width=3)
        draw.line([(cx - 8, 280), (cx + 6, 512)], fill=(72, 46, 25), width=3)
    for ny in [44, 468]:
        for nx in [50, 180, 330, 460]:
            draw.ellipse([nx - 7, ny - 7, nx + 7, ny + 7], fill=(54, 42, 34))
    img.save(os.path.join(HERE, "tex_crumble_wood.png"))

    # 2. tex_crumble_rope.png (256x256) - braided hemp lashing cord
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    braid = np.sin((xx + yy) * 0.45) * 0.14 + np.sin((xx - yy) * 0.45) * 0.08
    noise = rng.normal(0.0, 0.03, (h, w)).astype(np.float32)
    base = np.clip(0.95 + braid + noise, 0.55, 1.25)
    rr = np.clip(186.0 * base, 0, 255)
    rg = np.clip(154.0 * base, 0, 255)
    rb = np.clip(98.0 * base, 0, 255)
    Image.fromarray(np.stack([rr, rg, rb], axis=-1).astype(np.uint8), "RGB").save(
        os.path.join(HERE, "tex_crumble_rope.png")
    )


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, tex_path: str, roughness: float = 0.88):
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


def build_model() -> None:
    tex_wood = os.path.join(HERE, "tex_crumble_wood.png")
    tex_rope = os.path.join(HERE, "tex_crumble_rope.png")
    if not os.path.exists(tex_wood) or not os.path.exists(tex_rope):
        if HAS_PIL:
            generate_textures()
        else:
            subprocess.check_call(["python", __file__, "--textures"])

    clear_scene()
    col = bpy.context.scene.collection

    mat_wood = make_mat("mat_crumble_wood", tex_wood, roughness=0.88)
    mat_rope = make_mat("mat_crumble_rope", tex_rope, roughness=0.92)

    # CrumbleBridge OasisCrumble size = Vector3(2.0, 0.35, 2.2) (X, Y, Z in Godot)
    # In Blender: X = 2.00, Y = 2.20, Z in [-0.35 .. 0.00] so top surface aligns with y=0 in Godot!
    bm = bmesh.new()

    # Two under-stringer beams running along X (span = 2.00 m)
    for sy in (-0.72, 0.72):
        add_box(bm, Matrix.Translation((0.0, sy, -0.255)), (1.96, 0.22, 0.19), bevel=0.015, mat_idx=0)

    # Five weathered deck planks laid across Y (each ~0.39 m wide, total span ~2.18 m, X=2.0 m)
    y_offsets = [-0.88, -0.44, 0.0, 0.44, 0.88]
    tilts = [0.025, -0.02, 0.015, -0.03, 0.02]
    lengths = [2.00, 1.94, 2.00, 1.96, 2.00]
    for i, (py, tilt, plen) in enumerate(zip(y_offsets, tilts, lengths)):
        xf = Matrix.Translation((0.0, py, -0.08)) @ Matrix.Rotation(tilt, 4, "Z") @ Matrix.Rotation(tilt * 0.5, 4, "X")
        add_box(bm, xf, (plen, 0.37, 0.16), bevel=0.02, mat_idx=0)
        # Rope lashing collars wrapping each plank onto the two stringer beams
        for sy in (-0.72, 0.72):
            add_box(bm, Matrix.Translation((sy * 0.85, py, -0.145)), (0.14, 0.40, 0.27), bevel=0.015, mat_idx=1)

    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = False
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            v = lp.vert.co
            if az >= ax and az >= ay:
                lp[uv].uv = (v.x * 0.45 + 0.5, v.y * 0.45 + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv].uv = (v.y * 0.5 + 0.5, v.z * 1.4 + 0.5)
            else:
                lp[uv].uv = (v.x * 0.45 + 0.5, v.z * 1.4 + 0.5)

    mesh = bpy.data.meshes.new("BridgePlanks_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_wood)
    mesh.materials.append(mat_rope)
    col.objects.link(bpy.data.objects.new("BridgePlanks", mesh))

    blend_path = os.path.join(HERE, "desert_crumble_bridge.blend")
    glb_path = os.path.join(HERE, "desert_crumble_bridge.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=False, export_apply=True)
    print("DONE desert_crumble_bridge")


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
