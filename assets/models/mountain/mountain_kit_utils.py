"""
Shared Blender 5.2 utilities for Map 4 (Mountain Region) low-poly stylized 3D assets.
Conventions:
  - Blender +Z up, front faces +Y (Godot -Z after export_yup=True).
  - Bottom pivot at world z = 0 (min_z = 0.0).
  - Flat-shaded faceted low-poly (poly.use_smooth = False; never mesh.use_auto_smooth).
  - Pack all external textures into .blend and export .glb (export_apply=True, export_yup=True).
"""
from __future__ import annotations

import math
import os
import random
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

UTILS_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(UTILS_DIR, "..", "..", ".."))
TEX_DIR = os.path.join(REPO_ROOT, "assets", "textures", "mountain")


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Ensure a clean scene collection exists
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def _load_image(filename: str):
    path = os.path.join(TEX_DIR, filename)
    if not os.path.isfile(path):
        raise FileNotFoundError(f"Missing texture: {path}")
    for img in bpy.data.images:
        if os.path.abspath(img.filepath) == os.path.abspath(path):
            return img
    return bpy.data.images.load(path)


def make_textured_material(
    name: str,
    albedo_file: str,
    tint=(1.0, 1.0, 1.0, 1.0),
    roughness: float = 0.85,
    metallic: float = 0.0,
    emission_color=None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Base Color"].default_value = tint

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.location = (-450, 100)
    tex.image = _load_image(albedo_file)

    if tint != (1.0, 1.0, 1.0, 1.0):
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.location = (-140, 100)
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs[7].default_value = tint  # B color
        nt.links.new(tex.outputs["Color"], mix.inputs[6])  # A color
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    else:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    if emission_color is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_solid_material(
    name: str,
    color=(0.5, 0.5, 0.5, 1.0),
    roughness: float = 0.65,
    metallic: float = 0.0,
    emission_color=None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_color is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def flat_shade(obj: bpy.types.Object) -> None:
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = False


def box_project_uv(obj: bpy.types.Object, scale: float = 0.35) -> None:
    if obj.type != "MESH":
        return
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(me)
    bm.free()


def new_mesh_object(name: str, bm: bmesh.types.BMesh, mat=None, uv_scale: float = 0.35) -> bpy.types.Object:
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    if mat is not None:
        if isinstance(mat, (list, tuple)):
            for m in mat:
                obj.data.materials.append(m)
        else:
            obj.data.materials.append(mat)
    flat_shade(obj)
    box_project_uv(obj, scale=uv_scale)
    return obj


def add_box(
    bm: bmesh.types.BMesh,
    size=(1.0, 1.0, 1.0),
    center=(0.0, 0.0, 0.0),
    rot_deg=(0.0, 0.0, 0.0),
    bevel: float = 0.0,
    mat_idx: int = 0,
) -> list:
    sx, sy, sz = size
    m = Matrix.Translation(Vector(center)) @ Euler(
        (math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2])), "XYZ"
    ).to_matrix().to_4x4() @ Matrix.Diagonal((sx, sy, sz, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    verts = ret["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        for g in bev.get("faces", []):
            g.material_index = mat_idx
    return faces


def add_prism(
    bm: bmesh.types.BMesh,
    sides: int = 6,
    r_bot: float = 0.5,
    r_top: float = 0.5,
    height: float = 1.0,
    center_bot=(0.0, 0.0, 0.0),
    rot_deg=(0.0, 0.0, 0.0),
    bevel: float = 0.0,
    mat_idx: int = 0,
) -> list:
    m = Matrix.Translation(Vector(center_bot)) @ Euler(
        (math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2])), "XYZ"
    ).to_matrix().to_4x4()
    # create_cone builds centered at Z=0 from -depth/2 to +depth/2; shift by +height/2
    m = m @ Matrix.Translation((0.0, 0.0, height * 0.5))
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=sides,
        radius1=r_bot,
        radius2=r_top,
        depth=height,
        matrix=m,
    )
    verts = ret["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        for g in bev.get("faces", []):
            g.material_index = mat_idx
    return faces


def add_segment(
    bm: bmesh.types.BMesh,
    a,
    b,
    r_a: float = 0.2,
    r_b: float = 0.2,
    sides: int = 6,
    mat_idx: int = 0,
    twist_deg: float = 0.0,
) -> list:
    """Lăng trụ thuôn nối điểm a → b (bán kính r_a ở a, r_b ở b) – dùng cho xương, sừng, xích, thanh sắt."""
    va, vb = Vector(a), Vector(b)
    d = vb - va
    h = d.length
    if h < 1e-5:
        return []
    q = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized())
    m = Matrix.Translation(va) @ q.to_matrix().to_4x4() @ Matrix.Rotation(math.radians(twist_deg), 4, "Z")
    m = m @ Matrix.Translation((0.0, 0.0, h * 0.5))
    ret = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=sides, radius1=r_a, radius2=max(r_b, 0.0005), depth=h, matrix=m
    )
    faces = list({f for v in ret["verts"] for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    return faces


def add_chain(bm: bmesh.types.BMesh, a, b, link_len: float = 0.34, thick: float = 0.045, mat_idx: int = 0) -> None:
    """Xích sắt từ a tới b: các mắt xích (vòng dẹt 8 cạnh) xoay xen kẽ 90°."""
    va, vb = Vector(a), Vector(b)
    d = vb - va
    n = max(2, int(d.length / (link_len * 0.78)))
    q = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized())
    for i in range(n):
        c = va + d * ((i + 0.5) / n)
        rot = q.to_matrix().to_4x4() @ Matrix.Rotation(math.radians(90.0 * (i % 2)), 4, "Z")
        w = link_len * 0.34
        hh = link_len * 0.5
        for sx in (-1.0, 1.0):
            p0 = c + (rot @ Vector((sx * w, 0.0, -hh + thick)))
            p1 = c + (rot @ Vector((sx * w, 0.0, hh - thick)))
            add_segment(bm, p0, p1, thick, thick, 5, mat_idx)
        for sz in (-1.0, 1.0):
            p0 = c + (rot @ Vector((-w - thick * 0.6, 0.0, sz * (hh - thick))))
            p1 = c + (rot @ Vector((w + thick * 0.6, 0.0, sz * (hh - thick))))
            add_segment(bm, p0, p1, thick, thick, 5, mat_idx)


def add_faceted_rock(
    bm: bmesh.types.BMesh,
    radius_xyz=(1.0, 1.0, 1.0),
    center=(0.0, 0.0, 0.0),
    subdiv: int = 2,
    jitter: float = 0.22,
    seed: int = 1,
    flatten_bottom: bool = True,
    mat_idx: int = 0,
) -> list:
    rng = random.Random(seed)
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    verts = ret["verts"]
    rx, ry, rz = radius_xyz
    cx, cy, cz = center
    for v in verts:
        n = v.co.normalized()
        s = 1.0 + rng.uniform(-jitter, jitter)
        x = n.x * rx * s
        y = n.y * ry * s
        z = n.z * rz * s
        if flatten_bottom and z < -rz * 0.45:
            z = -rz * 0.45 + (z + rz * 0.45) * 0.2
        v.co = Vector((cx + x, cy + y, cz + z))
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    return faces


def ground_all_objects_min_z() -> float:
    deps = bpy.context.evaluated_depsgraph_get()
    min_z = math.inf
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for ob in meshes:
        for c in ob.bound_box:
            w = ob.matrix_world @ Vector(c)
            if w.z < min_z:
                min_z = w.z
    if math.isfinite(min_z) and abs(min_z) > 1e-5:
        for ob in bpy.context.scene.objects:
            if ob.parent is None:
                ob.location.z -= min_z
    return min_z


def finalize_and_export(out_dir: str, name: str, ground_z: bool = True) -> None:
    if ground_z:
        ground_all_objects_min_z()
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            flat_shade(ob)
    bpy.ops.file.pack_all()
    blend_path = os.path.join(out_dir, f"{name}.blend")
    glb_path = os.path.join(out_dir, f"{name}.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED {name}: {blend_path} + {glb_path}")
