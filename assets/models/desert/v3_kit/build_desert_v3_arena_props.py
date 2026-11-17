"""
Blender 5.2 Low-Poly Desert Arena Interior Props Generator
Generates 4 low-poly .glb props into assets/models/desert/v3_kit/:
  - arena_weapon_rack.glb   (timber weapon rack with 3 spears & shield)
  - arena_dry_bones.glb     (bleached ribcage & scattered dry bones)
  - arena_horned_skull.glb  (desert horned beast skull)
  - arena_crossed_spears.glb (twin crossed desert spears in stone cairn)
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, roughness=0.85, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (rgba[0], rgba[1], rgba[2], 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = metallic
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.22
    return mat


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
    ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r_bot, radius2=r_top, depth=height)
    bmesh.ops.transform(bm, matrix=xf, verts=ret["verts"])
    faces = list({f for v in ret["verts"] for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    return faces


def add_spear(bm, xf, length=2.05, mat_wood=0, mat_bronze=1, mat_cloth=2):
    # Shaft
    add_xform_cyl(bm, xf @ Matrix.Translation((0, 0, length * 0.45)), 0.032, 0.026, length * 0.90, segs=6, mat_idx=mat_wood)
    # Cloth grip wrap near upper third
    add_xform_cyl(bm, xf @ Matrix.Translation((0, 0, length * 0.58)), 0.038, 0.038, 0.22, segs=6, mat_idx=mat_cloth)
    # Bronze collar
    add_xform_cyl(bm, xf @ Matrix.Translation((0, 0, length * 0.89)), 0.045, 0.032, 0.08, segs=6, mat_idx=mat_bronze)
    # Faceted leaf spearhead (4-sided diamond pyramid)
    add_xform_cyl(bm, xf @ Matrix.Translation((0, 0, length * 0.96)), 0.068, 0.004, 0.28, segs=4, mat_idx=mat_bronze)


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
    if abs(min_z) > 1e-4:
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
    print(f"Exported {out_path} ({len(obj.data.polygons)} polys)")


def build_weapon_rack():
    clear_scene()
    m_wood = make_mat("mat_rack_wood", (0.42, 0.27, 0.15), roughness=0.82)
    m_bronze = make_mat("mat_rack_bronze", (0.72, 0.55, 0.24), roughness=0.42, metallic=0.68)
    m_cloth = make_mat("mat_rack_cloth", (0.68, 0.26, 0.18), roughness=0.90)
    m_stone = make_mat("mat_rack_stone", (0.76, 0.62, 0.42), roughness=0.88)
    mats = [m_wood, m_bronze, m_cloth, m_stone]
    bm = bmesh.new()

    # Side A-frame timber posts + feet
    for sgn in (-1.0, 1.0):
        px = sgn * 0.72
        add_xform_box(bm, Matrix.Translation((px, 0.0, 0.05)), (0.18, 0.62, 0.10), mat_idx=3)
        add_xform_box(bm, Matrix.Translation((px, -0.14, 0.72)) @ Matrix.Rotation(-0.20, 4, 'X'), (0.10, 0.10, 1.38), mat_idx=0)
        add_xform_box(bm, Matrix.Translation((px, 0.14, 0.72)) @ Matrix.Rotation(0.20, 4, 'X'), (0.10, 0.10, 1.38), mat_idx=0)
    # Crossbars (lower rest & top notched rail)
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.28)), (1.58, 0.14, 0.09), mat_idx=0)
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 1.24)), (1.64, 0.12, 0.10), mat_idx=0)
    # Bronze end caps
    for sgn in (-1.0, 1.0):
        add_xform_box(bm, Matrix.Translation((sgn * 0.72, 0.0, 1.38)), (0.16, 0.18, 0.10), mat_idx=1)

    # 3 upright spears leaning cleanly against the rack
    for i, sx in enumerate((-0.44, -0.10, 0.24)):
        tilt = -0.10 + i * 0.02
        s_xf = Matrix.Translation((sx, 0.06, 0.0)) @ Matrix.Rotation(tilt, 4, 'X')
        add_spear(bm, s_xf, length=1.95 + (i % 2) * 0.12, mat_wood=0, mat_bronze=1, mat_cloth=2)

    # Round bronze-rimmed shield leaning on the right end
    sh_xf = Matrix.Translation((0.52, -0.26, 0.44)) @ Matrix.Rotation(0.45, 4, 'X') @ Matrix.Rotation(-0.28, 4, 'Z')
    add_xform_cyl(bm, sh_xf @ Matrix.Rotation(math.pi * 0.5, 4, 'X'), 0.42, 0.42, 0.06, segs=12, mat_idx=0)
    add_xform_cyl(bm, sh_xf @ Matrix.Rotation(math.pi * 0.5, 4, 'X'), 0.45, 0.45, 0.04, segs=12, mat_idx=1)
    add_xform_cyl(bm, sh_xf @ Matrix.Translation((0, -0.04, 0)) @ Matrix.Rotation(math.pi * 0.5, 4, 'X'), 0.11, 0.05, 0.06, segs=8, mat_idx=1)

    finalize_export("arena_weapon_rack", bm, mats)


def build_dry_bones():
    clear_scene()
    m_bone = make_mat("mat_bone_bleached", (0.89, 0.84, 0.71), roughness=0.86)
    m_bone_dk = make_mat("mat_bone_aged", (0.77, 0.69, 0.54), roughness=0.90)
    mats = [m_bone, m_bone_dk]
    bm = bmesh.new()

    # Spine segments lying slightly curved on sand
    for i in range(6):
        t = i / 5.0
        sx = -0.45 + t * 0.85
        sy = 0.08 * math.sin(t * math.pi)
        ang_z = 0.18 * (0.5 - t)
        add_xform_box(bm, Matrix.Translation((sx, sy, 0.07)) @ Matrix.Rotation(ang_z, 4, 'Z'), (0.13, 0.11, 0.11), mat_idx=1, top_scale=(0.85, 0.85))

    # 5 pairs of curved low-poly ribs arching out from spine
    for i in range(5):
        rx = -0.35 + i * 0.16
        rib_scale = 1.0 - abs(i - 2) * 0.14
        for sgn in (-1.0, 1.0):
            # Lower rib arc
            xf1 = Matrix.Translation((rx, sgn * 0.18 * rib_scale, 0.12)) @ Matrix.Rotation(sgn * 0.75, 4, 'X') @ Matrix.Rotation(0.12, 4, 'Y')
            add_xform_box(bm, xf1, (0.055, 0.055, 0.28 * rib_scale), mat_idx=0)
            # Upper curved rib tip
            xf2 = Matrix.Translation((rx + 0.02, sgn * 0.26 * rib_scale, 0.26 * rib_scale)) @ Matrix.Rotation(sgn * -0.45, 4, 'X')
            add_xform_box(bm, xf2, (0.048, 0.048, 0.22 * rib_scale), mat_idx=0, top_scale=(0.7, 0.7))

    # Two scattered long bones (femurs with knuckle ends)
    for bx, by, rot_z in ((0.52, -0.22, 0.55), (-0.42, 0.34, -0.70)):
        b_xf = Matrix.Translation((bx, by, 0.05)) @ Matrix.Rotation(rot_z, 4, 'Z') @ Matrix.Rotation(math.pi * 0.5, 4, 'Y')
        add_xform_cyl(bm, b_xf, 0.036, 0.036, 0.52, segs=6, mat_idx=0)
        for end_z in (-0.25, 0.25):
            add_xform_box(bm, b_xf @ Matrix.Translation((0.02, 0.0, end_z)), (0.09, 0.07, 0.08), mat_idx=1)

    finalize_export("arena_dry_bones", bm, mats)


def build_horned_skull():
    clear_scene()
    m_bone = make_mat("mat_skull_ivory", (0.88, 0.82, 0.68), roughness=0.85)
    m_horn = make_mat("mat_skull_horn", (0.48, 0.39, 0.28), roughness=0.80)
    m_dark = make_mat("mat_skull_cavity", (0.16, 0.12, 0.09), roughness=0.95)
    mats = [m_bone, m_horn, m_dark]
    bm = bmesh.new()

    # Main cranium & tapered snout resting slightly tilted on sand
    tilt = Matrix.Rotation(-0.22, 4, 'X')
    add_xform_box(bm, tilt @ Matrix.Translation((0.0, 0.06, 0.28)), (0.56, 0.44, 0.34), mat_idx=0, top_scale=(0.82, 0.88))
    add_xform_box(bm, tilt @ Matrix.Translation((0.0, -0.32, 0.20)) @ Matrix.Rotation(0.28, 4, 'X'), (0.34, 0.46, 0.22), mat_idx=0, top_scale=(0.72, 0.85))
    # Dark eye sockets & nasal cavity
    for sgn in (-1.0, 1.0):
        add_xform_box(bm, tilt @ Matrix.Translation((sgn * 0.22, -0.06, 0.28)), (0.14, 0.14, 0.13), mat_idx=2)
    add_xform_box(bm, tilt @ Matrix.Translation((0.0, -0.50, 0.16)), (0.16, 0.12, 0.10), mat_idx=2)

    # Curved sweeping horns left & right (3-segment low-poly taper)
    for sgn in (-1.0, 1.0):
        h1 = tilt @ Matrix.Translation((sgn * 0.34, 0.10, 0.34)) @ Matrix.Rotation(sgn * -1.15, 4, 'Y')
        add_xform_cyl(bm, h1, 0.095, 0.072, 0.32, segs=7, mat_idx=1)
        h2 = tilt @ Matrix.Translation((sgn * 0.56, 0.06, 0.44)) @ Matrix.Rotation(sgn * -0.68, 4, 'Y') @ Matrix.Rotation(0.25, 4, 'X')
        add_xform_cyl(bm, h2, 0.072, 0.045, 0.34, segs=7, mat_idx=1)
        h3 = tilt @ Matrix.Translation((sgn * 0.66, -0.06, 0.62)) @ Matrix.Rotation(sgn * -0.15, 4, 'Y') @ Matrix.Rotation(0.50, 4, 'X')
        add_xform_cyl(bm, h3, 0.045, 0.010, 0.30, segs=6, mat_idx=1)

    finalize_export("arena_horned_skull", bm, mats)


def build_crossed_spears():
    clear_scene()
    m_wood = make_mat("mat_spear_wood", (0.44, 0.29, 0.16), roughness=0.82)
    m_bronze = make_mat("mat_spear_bronze", (0.74, 0.56, 0.24), roughness=0.40, metallic=0.70)
    m_cloth = make_mat("mat_spear_cloth", (0.70, 0.27, 0.18), roughness=0.90)
    m_stone = make_mat("mat_spear_cairn", (0.75, 0.60, 0.40), roughness=0.90)
    mats = [m_wood, m_bronze, m_cloth, m_stone]
    bm = bmesh.new()

    # Small sandstone cairn anchoring the crossed spear shafts
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.10)), (0.62, 0.48, 0.20), mat_idx=3, top_scale=(0.72, 0.72))
    add_xform_box(bm, Matrix.Translation((-0.18, 0.08, 0.14)) @ Matrix.Rotation(0.3, 4, 'Z'), (0.28, 0.24, 0.20), mat_idx=3, top_scale=(0.75, 0.75))
    add_xform_box(bm, Matrix.Translation((0.18, -0.06, 0.13)) @ Matrix.Rotation(-0.4, 4, 'Z'), (0.26, 0.22, 0.18), mat_idx=3, top_scale=(0.75, 0.75))

    # Twin crossed spears angled symmetrically
    add_spear(bm, Matrix.Translation((-0.34, 0.03, 0.0)) @ Matrix.Rotation(0.38, 4, 'Y'), length=2.15, mat_wood=0, mat_bronze=1, mat_cloth=2)
    add_spear(bm, Matrix.Translation((0.34, -0.03, 0.0)) @ Matrix.Rotation(-0.38, 4, 'Y'), length=2.15, mat_wood=0, mat_bronze=1, mat_cloth=2)

    finalize_export("arena_crossed_spears", bm, mats)


def main():
    build_weapon_rack()
    build_dry_bones()
    build_horned_skull()
    build_crossed_spears()
    print("✓ Built all 4 Desert V3 arena interior prop .glb models")


if __name__ == "__main__":
    main()
