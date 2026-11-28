"""
Blender 5.2 Low-Poly Desert V3 Concept C ("Thánh Đài Cổ Vật") Sanctuary Kit Generator
Generates 3 cleanly grounded (min_y == 0 in Godot) .glb assets into assets/models/desert/v3_kit/:
  - desert_anubis_statue.glb   (~3.1m tall, facing +Z, limestone/sandstone guardian + weathered gold/lapis)
  - desert_hieroglyph_stele.glb (~2.9m tall, facing +Z, carved stone stele with recessed hieroglyph reliefs)
  - desert_ruin_relief.glb     (~1.3m tall, ~2.2m wide, low weathered carved stone frieze <= 2.0m)

Blender 5.2 API rules:
- No mesh.use_auto_smooth
- For flat shading: poly.use_smooth = False
- Principled BSDF: "Base Color", "Roughness", "Metallic", "Specular IOR Level"
- Pivot (0, 0, 0) at ground center (min_z = 0 in Blender -> min_y = 0 in Godot)
- Blender -Y maps to Godot +Z with export_yup=True
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, roughness=0.86, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (rgba[0], rgba[1], rgba[2], 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = metallic
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.25
    return mat


def make_sanctuary_palette():
    m_limestone = make_mat("mat_sanctuary_limestone", (0.84, 0.74, 0.56), roughness=0.86)
    m_sandstone = make_mat("mat_sanctuary_sandstone", (0.70, 0.54, 0.34), roughness=0.90)
    m_sand_dark = make_mat("mat_sanctuary_sandstone_dk", (0.48, 0.35, 0.21), roughness=0.93)
    m_basalt = make_mat("mat_sanctuary_basalt", (0.17, 0.16, 0.17), roughness=0.80)
    m_gold = make_mat("mat_sanctuary_gold", (0.80, 0.61, 0.20), roughness=0.42, metallic=0.68)
    m_lapis = make_mat("mat_sanctuary_lapis", (0.12, 0.24, 0.48), roughness=0.55, metallic=0.10)
    return [m_limestone, m_sandstone, m_sand_dark, m_basalt, m_gold, m_lapis]


MAT_LIMESTONE = 0
MAT_SANDSTONE = 1
MAT_SAND_DARK = 2
MAT_BASALT = 3
MAT_GOLD = 4
MAT_LAPIS = 5


def add_xform_box(bm, xf, size_xyz, mat_idx=0, top_scale=(1.0, 1.0)):
    sx, sy, sz = size_xyz
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    tx, ty = top_scale
    coords = [
        (-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz),
        (-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz),
    ]
    vs = [bm.verts.new(xf @ Vector(c)) for c in coords]
    faces = [
        bm.faces.new([vs[3], vs[2], vs[1], vs[0]]),
        bm.faces.new([vs[4], vs[5], vs[6], vs[7]]),
        bm.faces.new([vs[0], vs[1], vs[5], vs[4]]),
        bm.faces.new([vs[2], vs[3], vs[7], vs[6]]),
        bm.faces.new([vs[3], vs[0], vs[4], vs[7]]),
        bm.faces.new([vs[1], vs[2], vs[6], vs[5]]),
    ]
    for f in faces:
        f.material_index = mat_idx
    return faces


def add_xform_cyl(bm, xf, r_bot, r_top, height, segs=8, mat_idx=0):
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=r_bot,
        radius2=r_top,
        depth=height,
    )
    bmesh.ops.transform(bm, matrix=xf, verts=ret["verts"])
    faces = list({f for v in ret["verts"] for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    return faces


def add_extruded_polygon_y(bm, pts_xz, y_center, thickness, mat_idx=0):
    """Extrude a closed 2D (x, z) polygon symmetrically along Y."""
    hy = thickness * 0.5
    front = [bm.verts.new((x, y_center - hy, z)) for (x, z) in pts_xz]
    back = [bm.verts.new((x, y_center + hy, z)) for (x, z) in pts_xz]
    n = len(pts_xz)
    faces = [
        bm.faces.new(front),
        bm.faces.new(list(reversed(back))),
    ]
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new([front[i], front[j], back[j], back[i]]))
    for f in faces:
        f.material_index = mat_idx
    return faces


def finalize_export(name, bm, mats):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    for poly in obj.data.polygons:
        poly.use_smooth = False

    min_z = min(v.co.z for v in obj.data.vertices)
    if abs(min_z) > 1e-5:
        for v in obj.data.vertices:
            v.co.z -= min_z
        obj.data.update()

    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    out_path = os.path.join(SCRIPT_DIR, f"{name}.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    zs = [v.co.z for v in obj.data.vertices]
    print(
        f"Exported {out_path} ({len(obj.data.polygons)} polys) "
        f"size_xyz=({max(xs)-min(xs):.3f}, {max(ys)-min(ys):.3f}, {max(zs)-min(zs):.3f}) min_z={min(zs):.4f}"
    )


def build_desert_anubis_statue():
    clear_scene()
    mats = make_sanctuary_palette()
    bm = bmesh.new()

    # 1. Stepped Limestone/Sandstone Guardian Plinth (z = 0.00 .. 0.60m)
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.12)), (1.38, 1.46, 0.24), mat_idx=MAT_SAND_DARK, top_scale=(0.94, 0.94))
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.38)), (1.16, 1.24, 0.28), mat_idx=MAT_LIMESTONE, top_scale=(0.95, 0.95))
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.55)), (1.20, 1.28, 0.07), mat_idx=MAT_SANDSTONE)
    # Plinth weathered gold rim & lapis front/side cartouche plaques
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.515)), (1.18, 1.26, 0.035), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((0.0, -0.61, 0.36)), (0.48, 0.04, 0.18), mat_idx=MAT_LAPIS)
    add_xform_box(bm, Matrix.Translation((0.0, -0.625, 0.36)), (0.14, 0.03, 0.12), mat_idx=MAT_GOLD)
    for sx in (-0.16, 0.16):
        add_xform_box(bm, Matrix.Translation((sx, -0.625, 0.36)), (0.04, 0.03, 0.13), mat_idx=MAT_GOLD)
    for sgn in (-1.0, 1.0):
        add_xform_box(bm, Matrix.Translation((sgn * 0.57, 0.0, 0.36)), (0.04, 0.44, 0.16), mat_idx=MAT_LAPIS)

    # 2. Classic Egyptian Dorsal Back Pillar (+Y rear, z = 0.58 .. 2.40m)
    add_xform_box(bm, Matrix.Translation((0.0, 0.32, 1.48)), (0.44, 0.24, 1.82), mat_idx=MAT_SANDSTONE, top_scale=(0.86, 0.90))
    add_xform_box(bm, Matrix.Translation((0.0, 0.44, 1.48)), (0.12, 0.04, 1.56), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((0.0, 0.445, 2.28)), (0.24, 0.05, 0.10), mat_idx=MAT_LAPIS)

    # 3. Striding Guardian Legs & Sandals (facing -Y / Godot +Z)
    # Left leg striding forward (-Y)
    add_xform_box(bm, Matrix.Translation((-0.20, -0.25, 0.63)), (0.20, 0.36, 0.10), mat_idx=MAT_SANDSTONE, top_scale=(0.88, 0.88))
    add_xform_cyl(bm, Matrix.Translation((-0.20, -0.18, 0.84)) @ Matrix.Rotation(-0.18, 4, 'X'), 0.095, 0.11, 0.38, segs=7, mat_idx=MAT_LIMESTONE)
    add_xform_cyl(bm, Matrix.Translation((-0.20, -0.10, 1.14)) @ Matrix.Rotation(-0.12, 4, 'X'), 0.125, 0.135, 0.32, segs=7, mat_idx=MAT_LIMESTONE)
    add_xform_cyl(bm, Matrix.Translation((-0.20, -0.20, 0.72)), 0.115, 0.115, 0.055, segs=8, mat_idx=MAT_GOLD)

    # Right leg planted back (+Y)
    add_xform_box(bm, Matrix.Translation((0.20, 0.06, 0.63)), (0.20, 0.34, 0.10), mat_idx=MAT_SANDSTONE, top_scale=(0.88, 0.88))
    add_xform_cyl(bm, Matrix.Translation((0.20, 0.10, 0.84)) @ Matrix.Rotation(0.08, 4, 'X'), 0.095, 0.11, 0.38, segs=7, mat_idx=MAT_LIMESTONE)
    add_xform_cyl(bm, Matrix.Translation((0.20, 0.06, 1.14)) @ Matrix.Rotation(0.06, 4, 'X'), 0.125, 0.135, 0.32, segs=7, mat_idx=MAT_LIMESTONE)
    add_xform_cyl(bm, Matrix.Translation((0.20, 0.10, 0.72)), 0.115, 0.115, 0.055, segs=8, mat_idx=MAT_GOLD)

    # 4. Pleated Shendyt Kilt, Gold Belt & Lapis Apron (z = 1.24 .. 1.66m)
    add_xform_box(bm, Matrix.Translation((0.0, -0.02, 1.43)), (0.72, 0.48, 0.38), mat_idx=MAT_LIMESTONE, top_scale=(0.84, 0.86))
    for kx in (-0.22, -0.11, 0.11, 0.22):
        add_xform_box(bm, Matrix.Translation((kx, -0.24, 1.43)), (0.045, 0.04, 0.34), mat_idx=MAT_SANDSTONE)
    add_xform_box(bm, Matrix.Translation((0.0, -0.02, 1.63)), (0.66, 0.44, 0.09), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((0.0, -0.245, 1.41)), (0.16, 0.07, 0.42), mat_idx=MAT_LAPIS)
    add_xform_box(bm, Matrix.Translation((0.0, -0.26, 1.22)), (0.19, 0.06, 0.08), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((0.0, -0.26, 1.63)), (0.19, 0.07, 0.10), mat_idx=MAT_LAPIS)

    # 5. Broad Guardian Torso & Ornate Usekh Collar (z = 1.66 .. 2.26m)
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 1.95)), (0.58, 0.38, 0.56), mat_idx=MAT_LIMESTONE, top_scale=(1.26, 1.08))
    add_xform_box(bm, Matrix.Translation((0.0, -0.18, 2.02)), (0.56, 0.10, 0.24), mat_idx=MAT_SANDSTONE, top_scale=(1.08, 1.0))
    # Usekh broad collar (lapis + weathered gold rings)
    add_xform_cyl(bm, Matrix.Translation((0.0, -0.02, 2.18)), 0.39, 0.36, 0.07, segs=10, mat_idx=MAT_LAPIS)
    add_xform_cyl(bm, Matrix.Translation((0.0, -0.02, 2.23)), 0.33, 0.29, 0.06, segs=10, mat_idx=MAT_GOLD)

    # 6. Arms, Gilded Ankh (Left) & Tall Was-Scepter (Right)
    # Left arm bent forward holding Ankh
    add_xform_cyl(bm, Matrix.Translation((-0.41, -0.02, 2.00)) @ Matrix.Rotation(0.22, 4, 'Y'), 0.105, 0.115, 0.44, segs=7, mat_idx=MAT_LIMESTONE)
    add_xform_cyl(bm, Matrix.Translation((-0.41, -0.18, 1.76)) @ Matrix.Rotation(1.10, 4, 'X'), 0.085, 0.095, 0.38, segs=7, mat_idx=MAT_LIMESTONE)
    add_xform_cyl(bm, Matrix.Translation((-0.42, -0.02, 2.04)), 0.12, 0.12, 0.06, segs=8, mat_idx=MAT_GOLD)
    add_xform_cyl(bm, Matrix.Translation((-0.41, -0.32, 1.70)) @ Matrix.Rotation(1.10, 4, 'X'), 0.095, 0.095, 0.06, segs=8, mat_idx=MAT_GOLD)
    # Gilded Ankh held in left hand
    ankh_x, ankh_y, ankh_z = -0.40, -0.40, 1.56
    add_xform_box(bm, Matrix.Translation((ankh_x, ankh_y, ankh_z)), (0.06, 0.06, 0.34), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((ankh_x, ankh_y, ankh_z + 0.07)), (0.24, 0.06, 0.06), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((ankh_x, ankh_y, ankh_z + 0.20)), (0.14, 0.06, 0.16), mat_idx=MAT_GOLD, top_scale=(0.8, 1.0))
    add_xform_box(bm, Matrix.Translation((ankh_x, ankh_y, ankh_z + 0.20)), (0.06, 0.075, 0.08), mat_idx=MAT_LAPIS)

    # Right arm gripping tall Was-Scepter grounded on plinth
    add_xform_cyl(bm, Matrix.Translation((0.41, -0.02, 2.00)) @ Matrix.Rotation(-0.22, 4, 'Y'), 0.105, 0.115, 0.44, segs=7, mat_idx=MAT_LIMESTONE)
    add_xform_cyl(bm, Matrix.Translation((0.41, -0.20, 1.78)) @ Matrix.Rotation(1.05, 4, 'X'), 0.085, 0.095, 0.38, segs=7, mat_idx=MAT_LIMESTONE)
    add_xform_cyl(bm, Matrix.Translation((0.42, -0.02, 2.04)), 0.12, 0.12, 0.06, segs=8, mat_idx=MAT_GOLD)
    add_xform_cyl(bm, Matrix.Translation((0.41, -0.34, 1.72)) @ Matrix.Rotation(1.05, 4, 'X'), 0.095, 0.095, 0.06, segs=8, mat_idx=MAT_GOLD)
    # Tall gilded Was-Scepter (z = 0.58 .. 2.52m)
    staff_x, staff_y = 0.41, -0.40
    add_xform_cyl(bm, Matrix.Translation((staff_x, staff_y, 1.50)), 0.040, 0.036, 1.84, segs=8, mat_idx=MAT_GOLD)
    add_xform_cyl(bm, Matrix.Translation((staff_x, staff_y, 0.62)), 0.075, 0.045, 0.09, segs=6, mat_idx=MAT_GOLD)
    add_xform_cyl(bm, Matrix.Translation((staff_x, staff_y, 2.38)), 0.065, 0.065, 0.08, segs=8, mat_idx=MAT_LAPIS)
    add_xform_box(bm, Matrix.Translation((staff_x, staff_y - 0.05, 2.47)), (0.07, 0.18, 0.09), mat_idx=MAT_GOLD, top_scale=(0.7, 0.7))

    # 7. Neck, Nemes Lappets, Jackal Head & Tall Ears (z = 2.24 .. 3.10m)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 2.31)), 0.15, 0.14, 0.16, segs=8, mat_idx=MAT_SAND_DARK)

    # Nemes headdress crown & shoulder lappets (lapis + weathered gold bands)
    add_xform_box(bm, Matrix.Translation((0.0, 0.08, 2.52)), (0.56, 0.40, 0.36), mat_idx=MAT_LAPIS, top_scale=(0.82, 0.86))
    for bz in (2.40, 2.52, 2.64):
        add_xform_box(bm, Matrix.Translation((0.0, 0.08, bz)), (0.57, 0.41, 0.035), mat_idx=MAT_GOLD)
    for sgn in (-1.0, 1.0):
        # Shoulder lappets hanging forward over chest
        add_xform_box(bm, Matrix.Translation((sgn * 0.23, -0.20, 2.12)), (0.14, 0.14, 0.44), mat_idx=MAT_LAPIS, top_scale=(0.88, 0.90))
        for lz in (1.96, 2.08, 2.20):
            add_xform_box(bm, Matrix.Translation((sgn * 0.23, -0.21, lz)), (0.15, 0.135, 0.03), mat_idx=MAT_GOLD)

    # Sculpted Jackal Cranium & Snout (facing -Y / Godot +Z)
    add_xform_box(bm, Matrix.Translation((0.0, -0.04, 2.53)), (0.32, 0.38, 0.30), mat_idx=MAT_SAND_DARK, top_scale=(0.84, 0.86))
    add_xform_box(bm, Matrix.Translation((0.0, -0.20, 2.62)), (0.28, 0.10, 0.10), mat_idx=MAT_SANDSTONE)
    # Forehead gold diadem & uraeus crest
    add_xform_box(bm, Matrix.Translation((0.0, -0.22, 2.66)), (0.28, 0.06, 0.05), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((0.0, -0.25, 2.71)), (0.07, 0.06, 0.10), mat_idx=MAT_GOLD, top_scale=(0.65, 0.8))

    # Elongated Jackal Snout pointing -Y (Godot +Z)
    add_xform_box(
        bm,
        Matrix.Translation((0.0, -0.36, 2.49)) @ Matrix.Rotation(0.08, 4, 'X'),
        (0.18, 0.42, 0.14),
        mat_idx=MAT_SAND_DARK,
        top_scale=(0.62, 0.88),
    )
    add_xform_box(bm, Matrix.Translation((0.0, -0.34, 2.40)), (0.14, 0.36, 0.08), mat_idx=MAT_SANDSTONE, top_scale=(0.68, 0.85))
    # Dark basalt nose tip
    add_xform_box(bm, Matrix.Translation((0.0, -0.57, 2.50)), (0.09, 0.08, 0.075), mat_idx=MAT_BASALT, top_scale=(0.75, 0.75))

    # Recessed eye hollows & lapis/gold eyes
    for sgn in (-1.0, 1.0):
        add_xform_box(bm, Matrix.Translation((sgn * 0.125, -0.18, 2.56)), (0.09, 0.10, 0.07), mat_idx=MAT_BASALT)
        add_xform_box(bm, Matrix.Translation((sgn * 0.132, -0.19, 2.56)), (0.085, 0.07, 0.045), mat_idx=MAT_GOLD)
        add_xform_box(bm, Matrix.Translation((sgn * 0.138, -0.195, 2.56)), (0.082, 0.045, 0.03), mat_idx=MAT_LAPIS)

    # Tall pointed Jackal Ears rising cleanly to z = 3.10m
    for sgn in (-1.0, 1.0):
        ear_xf = (
            Matrix.Translation((sgn * 0.135, 0.03, 2.86))
            @ Matrix.Rotation(sgn * -0.12, 4, 'Y')
            @ Matrix.Rotation(-0.08, 4, 'X')
        )
        add_xform_box(bm, ear_xf, (0.11, 0.12, 0.48), mat_idx=MAT_SAND_DARK, top_scale=(0.22, 0.30))
        # Inner ear weathered gold facet facing -Y
        inner_xf = (
            Matrix.Translation((sgn * 0.135, -0.015, 2.85))
            @ Matrix.Rotation(sgn * -0.12, 4, 'Y')
            @ Matrix.Rotation(-0.08, 4, 'X')
        )
        add_xform_box(bm, inner_xf, (0.065, 0.05, 0.38), mat_idx=MAT_GOLD, top_scale=(0.18, 0.30))

    finalize_export("desert_anubis_statue", bm, mats)


def build_desert_hieroglyph_stele():
    clear_scene()
    mats = make_sanctuary_palette()
    bm = bmesh.new()

    # 1. Stepped Carved Stone Pedestal (z = 0.00 .. 0.56m)
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.12)), (1.56, 0.96, 0.24), mat_idx=MAT_SAND_DARK, top_scale=(0.94, 0.92))
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.35)), (1.32, 0.78, 0.22), mat_idx=MAT_SANDSTONE, top_scale=(0.95, 0.94))
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.50)), (1.20, 0.64, 0.08), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((0.0, -0.315, 0.35)), (0.76, 0.05, 0.12), mat_idx=MAT_LAPIS)
    add_xform_box(bm, Matrix.Translation((0.0, -0.325, 0.35)), (0.28, 0.04, 0.07), mat_idx=MAT_GOLD)

    # 2. Monolithic Stele Main Body & Arched Crown (z = 0.54 .. 2.90m)
    # Extruded arched stele slab (back + recessed tablet bed)
    stele_pts = [
        (-0.56, 0.54),
        (0.56, 0.54),
        (0.56, 2.34),
        (0.49, 2.61),
        (0.32, 2.80),
        (0.00, 2.90),
        (-0.32, 2.80),
        (-0.49, 2.61),
        (-0.56, 2.34),
    ]
    add_extruded_polygon_y(bm, stele_pts, 0.04, 0.34, mat_idx=MAT_LIMESTONE)

    # Recessed dark sandstone front relief panel bed (y = -0.14 .. -0.11m)
    recess_pts = [
        (-0.42, 0.70),
        (0.42, 0.70),
        (0.42, 2.32),
        (0.36, 2.53),
        (0.22, 2.68),
        (0.00, 2.75),
        (-0.22, 2.68),
        (-0.36, 2.53),
        (-0.42, 2.32),
    ]
    add_extruded_polygon_y(bm, recess_pts, -0.135, 0.04, mat_idx=MAT_SAND_DARK)

    # Protruding carved border frame around recessed panel (creating true 0.08m relief pocket at -Y)
    # Bottom sill ledge
    add_xform_box(bm, Matrix.Translation((0.0, -0.175, 0.62)), (1.16, 0.13, 0.16), mat_idx=MAT_SANDSTONE)
    # Left & right border pilasters
    for sx in (-0.49, 0.49):
        add_xform_box(bm, Matrix.Translation((sx, -0.17, 1.51)), (0.14, 0.12, 1.66), mat_idx=MAT_SANDSTONE)
    # Curved top arch rim segments protruding to -0.225
    arch_segs = [
        (-0.49, 2.34, -0.45, 2.56, 0.16, 0.28),
        (-0.43, 2.56, -0.27, 2.74, 0.15, 0.28),
        (-0.27, 2.74, 0.00, 2.84, 0.14, 0.30),
        (0.27, 2.74, 0.00, 2.84, 0.14, 0.30),
        (0.43, 2.56, 0.27, 2.74, 0.15, 0.28),
        (0.49, 2.34, 0.45, 2.56, 0.16, 0.28),
    ]
    for x0, z0, x1, z1, thick, _ in arch_segs:
        mx, mz = (x0 + x1) * 0.5, (z0 + z1) * 0.5
        dx, dz = x1 - x0, z1 - z0
        seg_len = math.hypot(dx, dz) + 0.06
        ang = math.atan2(dz, dx)
        xf = Matrix.Translation((mx, -0.17, mz)) @ Matrix.Rotation(-ang, 4, 'Y')
        add_xform_box(bm, xf, (seg_len, 0.12, thick), mat_idx=MAT_SANDSTONE)

    # 3. Recessed Hieroglyph Reliefs facing -Y (Godot +Z)
    # Top Lunette Winged Sun Disk (z = 2.48m)
    add_xform_cyl(bm, Matrix.Translation((0.0, -0.165, 2.48)) @ Matrix.Rotation(math.pi * 0.5, 4, 'X'), 0.13, 0.13, 0.055, segs=10, mat_idx=MAT_GOLD)
    add_xform_cyl(bm, Matrix.Translation((0.0, -0.185, 2.48)) @ Matrix.Rotation(math.pi * 0.5, 4, 'X'), 0.075, 0.075, 0.03, segs=8, mat_idx=MAT_LAPIS)
    for sgn in (-1.0, 1.0):
        # Upper & lower carved wing tiers
        add_xform_box(bm, Matrix.Translation((sgn * 0.24, -0.16, 2.50)) @ Matrix.Rotation(sgn * 0.14, 4, 'Y'), (0.24, 0.045, 0.09), mat_idx=MAT_GOLD)
        add_xform_box(bm, Matrix.Translation((sgn * 0.22, -0.155, 2.42)) @ Matrix.Rotation(sgn * 0.10, 4, 'Y'), (0.18, 0.04, 0.055), mat_idx=MAT_LIMESTONE)

    # Horizontal Lapis Divider Bars (z = 2.24m and z = 1.18m)
    for dz in (2.24, 1.18):
        add_xform_box(bm, Matrix.Translation((0.0, -0.16, dz)), (0.82, 0.045, 0.065), mat_idx=MAT_LAPIS)
        for sx in (-0.36, 0.36):
            add_xform_box(bm, Matrix.Translation((sx, -0.175, dz)), (0.06, 0.035, 0.075), mat_idx=MAT_GOLD)

    # Vertical Column Ribs separating 3 hieroglyph registers (z = 1.24 .. 2.18m)
    for rx in (-0.14, 0.14):
        add_xform_box(bm, Matrix.Translation((rx, -0.16, 1.71)), (0.035, 0.045, 0.94), mat_idx=MAT_LIMESTONE)

    # Carved Hieroglyph Symbols in Left (-0.28), Center (0.0), Right (+0.28) Registers
    # Left column: Eye diamond, Ankh, Water zig-zag
    add_xform_box(bm, Matrix.Translation((-0.28, -0.165, 2.02)) @ Matrix.Rotation(math.pi * 0.25, 4, 'Y'), (0.12, 0.045, 0.12), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((-0.28, -0.175, 2.02)), (0.05, 0.04, 0.05), mat_idx=MAT_LAPIS)
    add_xform_box(bm, Matrix.Translation((-0.28, -0.165, 1.72)), (0.045, 0.045, 0.22), mat_idx=MAT_LIMESTONE)
    add_xform_box(bm, Matrix.Translation((-0.28, -0.165, 1.76)), (0.16, 0.045, 0.045), mat_idx=MAT_LIMESTONE)
    add_xform_box(bm, Matrix.Translation((-0.28, -0.165, 1.42)), (0.17, 0.045, 0.045), mat_idx=MAT_LAPIS)
    add_xform_box(bm, Matrix.Translation((-0.28, -0.165, 1.33)), (0.17, 0.045, 0.045), mat_idx=MAT_LAPIS)

    # Center column: Tall Djed-pillar + Scarab sun + Chevron
    add_xform_box(bm, Matrix.Translation((0.0, -0.165, 1.92)), (0.07, 0.045, 0.34), mat_idx=MAT_GOLD)
    for pz in (1.96, 2.04, 2.11):
        add_xform_box(bm, Matrix.Translation((0.0, -0.17, pz)), (0.18, 0.045, 0.04), mat_idx=MAT_GOLD)
    add_xform_cyl(bm, Matrix.Translation((0.0, -0.165, 1.62)) @ Matrix.Rotation(math.pi * 0.5, 4, 'X'), 0.08, 0.08, 0.045, segs=8, mat_idx=MAT_LAPIS)
    add_xform_box(bm, Matrix.Translation((0.0, -0.165, 1.38)) @ Matrix.Rotation(math.pi * 0.25, 4, 'Y'), (0.13, 0.045, 0.13), mat_idx=MAT_LIMESTONE)

    # Right column: Obelisk-feather, Ankh, Offering bowl
    add_xform_box(bm, Matrix.Translation((0.28, -0.165, 2.00)), (0.075, 0.045, 0.26), mat_idx=MAT_LIMESTONE, top_scale=(0.45, 1.0))
    add_xform_box(bm, Matrix.Translation((0.28, -0.165, 1.70)), (0.045, 0.045, 0.20), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((0.28, -0.165, 1.74)), (0.15, 0.045, 0.045), mat_idx=MAT_GOLD)
    add_xform_box(bm, Matrix.Translation((0.28, -0.165, 1.40)), (0.16, 0.045, 0.09), mat_idx=MAT_LAPIS, top_scale=(1.2, 1.0))

    # Bottom Royal Cartouche Plaque (z = 0.80 .. 1.10m)
    add_xform_box(bm, Matrix.Translation((0.0, -0.165, 0.94)), (0.58, 0.05, 0.22), mat_idx=MAT_LAPIS)
    add_xform_box(bm, Matrix.Translation((0.0, -0.18, 0.94)), (0.48, 0.04, 0.14), mat_idx=MAT_SAND_DARK)
    for cx in (-0.14, 0.0, 0.14):
        add_xform_box(bm, Matrix.Translation((cx, -0.19, 0.94)), (0.07, 0.035, 0.09), mat_idx=MAT_GOLD)

    # Rear stone ashlar bands (+Y) so stele reads finished from all angles
    for rz in (1.18, 1.75, 2.24):
        add_xform_box(bm, Matrix.Translation((0.0, 0.215, rz)), (0.98, 0.03, 0.06), mat_idx=MAT_SAND_DARK)

    finalize_export("desert_hieroglyph_stele", bm, mats)


def build_desert_ruin_relief():
    clear_scene()
    mats = make_sanctuary_palette()
    bm = bmesh.new()

    # Low weathered carved stone frieze suitable for low terrace perimeters (<= 2.0m):
    # Target: ~1.30m tall, ~2.20m wide, grounded min_z = 0
    # 1. Weathered Stepped Plinth Footing (z = 0.00 .. 0.24m)
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.12)), (2.20, 0.56, 0.24), mat_idx=MAT_SAND_DARK, top_scale=(0.96, 0.92))
    # Chipped protruding footing block on left end
    add_xform_box(bm, Matrix.Translation((-0.90, -0.02, 0.10)), (0.38, 0.58, 0.18), mat_idx=MAT_SANDSTONE, top_scale=(0.92, 0.92))

    # 2. Main Frieze Wall Core (z = 0.24 .. 1.08m)
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.66)), (2.10, 0.34, 0.84), mat_idx=MAT_SAND_DARK)

    # 4 Carved Pilasters framing 3 relief bays (x = -0.98, -0.34, +0.34, +0.98)
    for i, px in enumerate((-0.98, -0.34, 0.34, 0.98)):
        # Rightmost pilaster slightly weathered/shorter for ruined character
        h_pil = 0.76 if i == 3 else 0.84
        cz_pil = 0.24 + h_pil * 0.5
        add_xform_box(bm, Matrix.Translation((px, 0.0, cz_pil)), (0.16, 0.44, h_pil), mat_idx=MAT_LIMESTONE)
        add_xform_box(bm, Matrix.Translation((px, 0.0, 0.29)), (0.20, 0.48, 0.10), mat_idx=MAT_SANDSTONE)
        if i < 3:
            add_xform_box(bm, Matrix.Translation((px, 0.0, 1.03)), (0.20, 0.48, 0.10), mat_idx=MAT_SANDSTONE)

    # 3. Carved Relief Bays on BOTH Front (-Y) and Back (+Y)
    for y_sgn in (-1.0, 1.0):
        # Center bay (x = 0): Winged Sun & Lapis Scarab/Diamond Emblem
        add_xform_cyl(
            bm,
            Matrix.Translation((0.0, y_sgn * 0.185, 0.68)) @ Matrix.Rotation(math.pi * 0.5, 4, 'X'),
            0.13, 0.13, 0.06, segs=8, mat_idx=MAT_GOLD,
        )
        add_xform_box(
            bm,
            Matrix.Translation((0.0, y_sgn * 0.20, 0.68)) @ Matrix.Rotation(math.pi * 0.25, 4, 'Y'),
            (0.11, 0.04, 0.11),
            mat_idx=MAT_LAPIS,
        )
        for wx in (-0.19, 0.19):
            add_xform_box(bm, Matrix.Translation((wx, y_sgn * 0.18, 0.72)), (0.16, 0.05, 0.075), mat_idx=MAT_LIMESTONE)
            add_xform_box(bm, Matrix.Translation((wx * 0.95, y_sgn * 0.18, 0.63)), (0.13, 0.05, 0.055), mat_idx=MAT_SANDSTONE)

        # Left & Right bays (x = ±0.66): Carved Sun-Chevron & Lapis Inlay Frieze
        for bx in (-0.66, 0.66):
            add_xform_box(
                bm,
                Matrix.Translation((bx, y_sgn * 0.185, 0.66)) @ Matrix.Rotation(math.pi * 0.25, 4, 'Y'),
                (0.24, 0.055, 0.24),
                mat_idx=MAT_LIMESTONE,
            )
            add_xform_box(
                bm,
                Matrix.Translation((bx, y_sgn * 0.20, 0.66)) @ Matrix.Rotation(math.pi * 0.25, 4, 'Y'),
                (0.13, 0.045, 0.13),
                mat_idx=MAT_LAPIS,
            )
            add_xform_box(bm, Matrix.Translation((bx, y_sgn * 0.21, 0.66)), (0.06, 0.04, 0.06), mat_idx=MAT_GOLD)
            # Horizontal carved border rails above and below bay
            add_xform_box(bm, Matrix.Translation((bx, y_sgn * 0.18, 0.93)), (0.48, 0.05, 0.06), mat_idx=MAT_SANDSTONE)
            add_xform_box(bm, Matrix.Translation((bx, y_sgn * 0.18, 0.37)), (0.48, 0.05, 0.06), mat_idx=MAT_SANDSTONE)

    # 4. Weathered Cavetto Cornice Cap (z = 1.08 .. 1.30m)
    # Main intact cornice spanning x = -1.10 .. +0.62
    add_xform_box(bm, Matrix.Translation((-0.24, 0.0, 1.15)), (1.72, 0.46, 0.14), mat_idx=MAT_SANDSTONE, top_scale=(1.02, 1.08))
    add_xform_box(bm, Matrix.Translation((-0.24, 0.0, 1.25)), (1.76, 0.52, 0.10), mat_idx=MAT_LIMESTONE, top_scale=(1.02, 1.04))
    # Gold & lapis dentil band along front/back under cornice
    add_xform_box(bm, Matrix.Translation((-0.24, 0.0, 1.06)), (1.70, 0.42, 0.04), mat_idx=MAT_GOLD)
    # Broken/eroded right cornice fragment (x = +0.84, lower stepped height z = 1.00 .. 1.16m)
    add_xform_box(bm, Matrix.Translation((0.83, 0.0, 1.08)), (0.44, 0.42, 0.14), mat_idx=MAT_SANDSTONE, top_scale=(0.88, 0.92))

    finalize_export("desert_ruin_relief", bm, mats)


def main():
    build_desert_anubis_statue()
    build_desert_hieroglyph_stele()
    build_desert_ruin_relief()


if __name__ == "__main__":
    main()
