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


def add_spear(bm, xf, length=2.05, mat_wood=0, mat_metal=1, mat_leather=2, mat_rust=3, mat_wood_dk=4):
    # Aged timber shaft with darker worn base ferrule
    add_xform_cyl(bm, xf @ Matrix.Translation((0, 0, length * 0.45)), 0.032, 0.026, length * 0.88, segs=6, mat_idx=mat_wood)
    add_xform_cyl(bm, xf @ Matrix.Translation((0, 0, 0.08)), 0.036, 0.033, 0.14, segs=6, mat_idx=mat_wood_dk)
    # Ragged 3-band tattered leather grip wrap
    for idx, (dz, r_off, tw) in enumerate(((-0.075, 0.037, 0.12), (0.0, 0.041, -0.18), (0.075, 0.036, 0.22))):
        add_xform_cyl(
            bm,
            xf @ Matrix.Translation((0, 0, length * 0.58 + dz)) @ Matrix.Rotation(tw, 4, 'Z'),
            r_off, r_off - 0.002, 0.068, segs=6, mat_idx=mat_leather if idx != 1 else mat_wood_dk,
        )
    # Rusted iron binding collar + ring
    add_xform_cyl(bm, xf @ Matrix.Translation((0, 0, length * 0.885)), 0.046, 0.033, 0.09, segs=6, mat_idx=mat_rust)
    # Tarnished, dull dark bronze/iron leaf spearhead
    add_xform_cyl(bm, xf @ Matrix.Translation((0, 0, length * 0.96)), 0.068, 0.004, 0.28, segs=4, mat_idx=mat_metal)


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
    m_wood = make_mat("mat_rack_wood", (0.068, 0.038, 0.019), roughness=0.92)
    m_metal = make_mat("mat_rack_tarnished", (0.072, 0.058, 0.042), roughness=0.78, metallic=0.38)
    m_leather = make_mat("mat_rack_leather", (0.055, 0.020, 0.014), roughness=0.96)
    m_stone = make_mat("mat_rack_stone", (0.088, 0.066, 0.044), roughness=0.95)
    m_wood_dk = make_mat("mat_rack_wood_dk", (0.034, 0.019, 0.011), roughness=0.95)
    m_rust = make_mat("mat_rack_rust", (0.046, 0.025, 0.017), roughness=0.88, metallic=0.32)
    mats = [m_wood, m_metal, m_leather, m_stone, m_wood_dk, m_rust]
    bm = bmesh.new()

    # Asymmetric chipped & weathered stone plinth feet with darker grime caps
    for i, sgn in enumerate((-1.0, 1.0)):
        px = sgn * 0.72
        foot_rot = 0.05 if i == 0 else -0.07
        add_xform_box(bm, Matrix.Translation((px, 0.0, 0.05)) @ Matrix.Rotation(foot_rot, 4, 'Z'), (0.20, 0.64, 0.10), mat_idx=3, top_scale=(0.86, 0.90))
        add_xform_box(bm, Matrix.Translation((px + sgn * 0.04, -0.18, 0.09)) @ Matrix.Rotation(foot_rot * 2.0, 4, 'Z'), (0.14, 0.22, 0.06), mat_idx=4, top_scale=(0.8, 0.8))
        # A-frame weathered timber posts + darker charred bases + rusted iron joint bands
        add_xform_box(bm, Matrix.Translation((px, -0.14, 0.72)) @ Matrix.Rotation(-0.20, 4, 'X'), (0.10, 0.10, 1.38), mat_idx=0, top_scale=(0.90, 0.90))
        add_xform_box(bm, Matrix.Translation((px, 0.14, 0.72)) @ Matrix.Rotation(0.20, 4, 'X'), (0.10, 0.10, 1.38), mat_idx=4, top_scale=(0.90, 0.90))
        add_xform_box(bm, Matrix.Translation((px, 0.0, 1.24)), (0.14, 0.16, 0.13), mat_idx=5)

    # Slightly sagging / crooked crossbars with iron nails/straps & worn wooden pegs
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.28)) @ Matrix.Rotation(-0.02, 4, 'Y'), (1.58, 0.14, 0.09), mat_idx=4)
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 1.24)) @ Matrix.Rotation(0.035, 4, 'Y'), (1.64, 0.12, 0.10), mat_idx=0)
    for peg_x in (-0.54, -0.22, 0.08, 0.36):
        add_xform_box(bm, Matrix.Translation((peg_x, -0.08, 1.24)), (0.04, 0.09, 0.04), mat_idx=4)

    # Battered iron end caps (slightly skewed)
    for sgn in (-1.0, 1.0):
        add_xform_box(bm, Matrix.Translation((sgn * 0.72, 0.0, 1.37)) @ Matrix.Rotation(sgn * 0.04, 4, 'Y'), (0.16, 0.18, 0.10), mat_idx=5, top_scale=(0.88, 0.88))

    # 3 old spears resting unevenly against the sagging rack
    spear_specs = (
        (-0.44, 0.06, -0.10, 0.03, 1.94),
        (-0.10, 0.07, -0.14, -0.05, 2.08),
        (0.23, 0.05, -0.08, 0.02, 1.90),
    )
    for sx, sy, tilt_x, tilt_y, slen in spear_specs:
        s_xf = Matrix.Translation((sx, sy, 0.0)) @ Matrix.Rotation(tilt_x, 4, 'X') @ Matrix.Rotation(tilt_y, 4, 'Y')
        add_spear(bm, s_xf, length=slen, mat_wood=0, mat_metal=1, mat_leather=2, mat_rust=5, mat_wood_dk=4)

    # Battle-worn dark wood & rusted-iron shield (planked face, iron repair straps, dull boss)
    sh_xf = Matrix.Translation((0.52, -0.26, 0.44)) @ Matrix.Rotation(0.45, 4, 'X') @ Matrix.Rotation(-0.28, 4, 'Z')
    # Heavy rusted iron rim + darker planked wood face
    add_xform_cyl(bm, sh_xf @ Matrix.Rotation(math.pi * 0.5, 4, 'X'), 0.44, 0.44, 0.042, segs=10, mat_idx=5)
    add_xform_cyl(bm, sh_xf @ Matrix.Rotation(math.pi * 0.5, 4, 'X'), 0.40, 0.40, 0.062, segs=10, mat_idx=4)
    # Recessed weathered central plank & diagonal iron repair brace
    add_xform_box(bm, sh_xf @ Matrix.Translation((0.0, -0.015, 0.0)), (0.70, 0.045, 0.22), mat_idx=0)
    add_xform_box(bm, sh_xf @ Matrix.Translation((0.02, -0.035, 0.0)) @ Matrix.Rotation(0.35, 4, 'Y'), (0.74, 0.022, 0.07), mat_idx=5)
    # Tarnished center shield boss with battered dimple
    add_xform_cyl(bm, sh_xf @ Matrix.Translation((0, -0.048, 0)) @ Matrix.Rotation(math.pi * 0.5, 4, 'X'), 0.12, 0.055, 0.065, segs=8, mat_idx=1)

    finalize_export("arena_weapon_rack", bm, mats)


def build_dry_bones():
    clear_scene()
    m_bone = make_mat("mat_bone_bleached", (0.50, 0.45, 0.35), roughness=0.88)
    m_bone_dk = make_mat("mat_bone_aged", (0.31, 0.26, 0.19), roughness=0.93)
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
    m_bone = make_mat("mat_skull_ivory", (0.50, 0.44, 0.34), roughness=0.88)
    m_horn = make_mat("mat_skull_horn", (0.16, 0.11, 0.07), roughness=0.86)
    m_dark = make_mat("mat_skull_cavity", (0.09, 0.06, 0.045), roughness=0.96)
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
    m_wood = make_mat("mat_spear_wood", (0.065, 0.036, 0.018), roughness=0.92)
    m_metal = make_mat("mat_spear_tarnished", (0.068, 0.056, 0.040), roughness=0.78, metallic=0.38)
    m_leather = make_mat("mat_spear_leather", (0.055, 0.020, 0.014), roughness=0.96)
    m_stone = make_mat("mat_spear_cairn", (0.085, 0.064, 0.042), roughness=0.95)
    m_wood_dk = make_mat("mat_spear_wood_dk", (0.032, 0.018, 0.010), roughness=0.95)
    m_rust = make_mat("mat_spear_rust", (0.045, 0.024, 0.017), roughness=0.88, metallic=0.32)
    m_stone_dk = make_mat("mat_spear_cairn_dk", (0.048, 0.036, 0.024), roughness=0.96)
    mats = [m_wood, m_metal, m_leather, m_stone, m_wood_dk, m_rust, m_stone_dk]
    bm = bmesh.new()

    # Dark weathered multi-rock cairn anchoring the crossed spears
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 0.10)), (0.64, 0.50, 0.20), mat_idx=3, top_scale=(0.70, 0.72))
    add_xform_box(bm, Matrix.Translation((-0.20, 0.09, 0.14)) @ Matrix.Rotation(0.32, 4, 'Z'), (0.28, 0.24, 0.21), mat_idx=6, top_scale=(0.74, 0.74))
    add_xform_box(bm, Matrix.Translation((0.19, -0.07, 0.13)) @ Matrix.Rotation(-0.42, 4, 'Z'), (0.26, 0.22, 0.19), mat_idx=3, top_scale=(0.74, 0.74))
    add_xform_box(bm, Matrix.Translation((0.04, 0.14, 0.12)) @ Matrix.Rotation(0.18, 4, 'Y'), (0.22, 0.18, 0.15), mat_idx=6, top_scale=(0.70, 0.70))

    # Twin weathered crossed spears (one slightly more skewed)
    add_spear(bm, Matrix.Translation((-0.34, 0.03, 0.0)) @ Matrix.Rotation(0.38, 4, 'Y'), length=2.15, mat_wood=0, mat_metal=1, mat_leather=2, mat_rust=5, mat_wood_dk=4)
    add_spear(bm, Matrix.Translation((0.35, -0.04, 0.0)) @ Matrix.Rotation(-0.41, 4, 'Y') @ Matrix.Rotation(0.04, 4, 'X'), length=2.08, mat_wood=0, mat_metal=1, mat_leather=2, mat_rust=5, mat_wood_dk=4)

    finalize_export("arena_crossed_spears", bm, mats)


def main():
    build_weapon_rack()
    build_dry_bones()
    build_horned_skull()
    build_crossed_spears()
    print("✓ Built all 4 Desert V3 arena interior prop .glb models")


if __name__ == "__main__":
    main()
