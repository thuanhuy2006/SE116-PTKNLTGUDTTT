"""
Blender 5.2 Low-Poly Desert V3 Wayfinding Kit Generator
Generates 2 low-poly .glb props into assets/models/desert/v3_kit/:
  - desert_signpost.glb         (~2.6m tall directional arrow signpost pointing +X)
  - desert_waymarker_banner.glb (~3.4m tall main-route orange-red swallowtail banner)
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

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
            bsdf.inputs["Specular IOR Level"].default_value = 0.25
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


def add_quad_slab(bm, p0, p1, p2, p3, thickness_y, mat_idx=0):
    """Build a solid 3D slab from 4 corner points (Vector) extruded +/- half-thickness along Y."""
    hy = thickness_y * 0.5
    off = Vector((0.0, hy, 0.0))
    f_vs = [bm.verts.new(p - off) for p in (p0, p1, p2, p3)]
    b_vs = [bm.verts.new(p + off) for p in (p0, p1, p2, p3)]
    faces = [
        bm.faces.new(f_vs),
        bm.faces.new(list(reversed(b_vs))),
        bm.faces.new([f_vs[0], f_vs[1], b_vs[1], b_vs[0]]),
        bm.faces.new([f_vs[1], f_vs[2], b_vs[2], b_vs[1]]),
        bm.faces.new([f_vs[2], f_vs[3], b_vs[3], b_vs[2]]),
        bm.faces.new([f_vs[3], f_vs[0], b_vs[0], b_vs[3]]),
    ]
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


def build_desert_signpost():
    clear_scene()
    m_sand = make_mat("mat_sign_sandstone", (0.64, 0.48, 0.30), roughness=0.90)
    m_sand_dk = make_mat("mat_sign_sandstone_dk", (0.46, 0.33, 0.20), roughness=0.94)
    m_timber = make_mat("mat_sign_timber", (0.095, 0.055, 0.028), roughness=0.90)
    m_timber_dk = make_mat("mat_sign_timber_dk", (0.055, 0.032, 0.016), roughness=0.93)
    m_bronze = make_mat("mat_sign_bronze", (0.74, 0.55, 0.20), roughness=0.38, metallic=0.65)
    m_terracotta = make_mat("mat_sign_terracotta", (0.78, 0.26, 0.10), roughness=0.76)
    mats = [m_sand, m_sand_dk, m_timber, m_timber_dk, m_bronze, m_terracotta]
    bm = bmesh.new()

    # Octagonal sandstone base (2 stepped tiers, z=0..0.34m)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 0.09)), 0.34, 0.30, 0.18, segs=8, mat_idx=0)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 0.24)), 0.25, 0.20, 0.12, segs=8, mat_idx=1)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 0.32)), 0.17, 0.15, 0.05, segs=8, mat_idx=0)

    # Dark timber post (z=0.28..2.44m)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 1.36)), 0.105, 0.088, 2.16, segs=8, mat_idx=2)

    # Bronze collars (base socket, sign mount collars, top finial collar)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 0.37)), 0.125, 0.118, 0.07, segs=8, mat_idx=4)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 1.71)), 0.122, 0.122, 0.06, segs=8, mat_idx=4)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 1.97)), 0.128, 0.128, 0.08, segs=8, mat_idx=4)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 2.23)), 0.118, 0.118, 0.06, segs=8, mat_idx=4)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 2.43)), 0.112, 0.124, 0.06, segs=8, mat_idx=4)

    # Top stepped pyramid finial (reaches z=2.60m, readable from top-down camera)
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 2.49)), (0.24, 0.24, 0.06), mat_idx=0, top_scale=(0.82, 0.82))
    add_xform_box(bm, Matrix.Translation((0.0, 0.0, 2.56)), (0.16, 0.16, 0.08), mat_idx=4, top_scale=(0.18, 0.18))

    # Bold directional arrow sign pointing along +X (total X ~1.38m, height ~0.48m, centered z=1.97m)
    sign_z = 1.97
    # Main dark timber arrow body (tail x=-0.52 to tip x=+0.86)
    arrow_pts = [
        (-0.52, sign_z - 0.19),
        (0.32, sign_z - 0.19),
        (0.32, sign_z - 0.26),
        (0.86, sign_z),
        (0.32, sign_z + 0.26),
        (0.32, sign_z + 0.19),
        (-0.52, sign_z + 0.19),
        (-0.42, sign_z),
    ]
    add_extruded_polygon_y(bm, arrow_pts, 0.0, 0.14, mat_idx=3)

    # Inner weathered plank highlight core
    plank_pts = [
        (-0.44, sign_z - 0.14),
        (0.30, sign_z - 0.14),
        (0.30, sign_z - 0.20),
        (0.75, sign_z),
        (0.30, sign_z + 0.20),
        (0.30, sign_z + 0.14),
        (-0.44, sign_z + 0.14),
        (-0.36, sign_z),
    ]
    add_extruded_polygon_y(bm, plank_pts, 0.0, 0.155, mat_idx=2)

    # Warm terracotta top & bottom contrast trim rails + arrowhead trim
    add_xform_box(bm, Matrix.Translation((-0.06, 0.0, sign_z + 0.205)), (0.86, 0.175, 0.06), mat_idx=5)
    add_xform_box(bm, Matrix.Translation((-0.06, 0.0, sign_z - 0.205)), (0.86, 0.175, 0.06), mat_idx=5)
    # Bronze trim caps on top/bottom rail ends and arrowhead tip collar
    add_xform_box(bm, Matrix.Translation((-0.50, 0.0, sign_z + 0.205)), (0.08, 0.185, 0.07), mat_idx=4)
    add_xform_box(bm, Matrix.Translation((-0.50, 0.0, sign_z - 0.205)), (0.08, 0.185, 0.07), mat_idx=4)

    # Raised terracotta & bronze arrowhead chevron border (both +/-Y faces and +Z top readability)
    head_rim = [
        (0.30, sign_z - 0.25),
        (0.85, sign_z),
        (0.30, sign_z + 0.25),
        (0.24, sign_z + 0.19),
        (0.66, sign_z),
        (0.24, sign_z - 0.19),
    ]
    add_extruded_polygon_y(bm, head_rim, 0.0, 0.18, mat_idx=5)

    # Raised geometric chevron / pyramid emblems on front & back faces (-Y / +Y)
    for y_sgn in (-1.0, 1.0):
        # Stepped geometric pyramid medallion at post junction
        add_xform_box(bm, Matrix.Translation((-0.26, y_sgn * 0.095, sign_z)), (0.18, 0.035, 0.18), mat_idx=4, top_scale=(0.75, 0.75))
        add_xform_box(bm, Matrix.Translation((-0.26, y_sgn * 0.115, sign_z)), (0.10, 0.025, 0.10), mat_idx=5)
        # Double raised chevron bars pointing +X
        for cx in (0.04, 0.22):
            chev_xf_top = Matrix.Translation((cx, y_sgn * 0.095, sign_z + 0.055)) @ Matrix.Rotation(-0.65, 4, 'Y')
            chev_xf_bot = Matrix.Translation((cx, y_sgn * 0.095, sign_z - 0.055)) @ Matrix.Rotation(0.65, 4, 'Y')
            add_xform_box(bm, chev_xf_top, (0.14, 0.035, 0.055), mat_idx=4)
            add_xform_box(bm, chev_xf_bot, (0.14, 0.035, 0.055), mat_idx=4)

    # Raised top-ridge chevrons on +Z edge of the arrow for clear 40-degree top-down readability
    for tx in (-0.30, 0.04, 0.36):
        add_xform_box(
            bm,
            Matrix.Translation((tx, 0.0, sign_z + 0.245)) @ Matrix.Rotation(math.pi * 0.25, 4, 'Z'),
            (0.11, 0.11, 0.045),
            mat_idx=4,
            top_scale=(0.45, 0.45),
        )
    # Bright terracotta dorsal spine pointing toward +X tip on top slope of arrowhead
    add_xform_box(
        bm,
        Matrix.Translation((0.57, 0.0, sign_z + 0.14)) @ Matrix.Rotation(0.42, 4, 'Y'),
        (0.46, 0.10, 0.045),
        mat_idx=4,
    )

    finalize_export("desert_signpost", bm, mats)


def build_desert_waymarker_banner():
    clear_scene()
    m_sand = make_mat("mat_banner_sandstone", (0.64, 0.48, 0.30), roughness=0.90)
    m_sand_dk = make_mat("mat_banner_sandstone_dk", (0.46, 0.33, 0.20), roughness=0.94)
    m_timber = make_mat("mat_banner_timber", (0.095, 0.055, 0.028), roughness=0.90)
    m_cloth = make_mat("mat_banner_cloth_red", (0.88, 0.24, 0.09), roughness=0.82)
    m_cloth_dk = make_mat("mat_banner_cloth_shade", (0.66, 0.15, 0.06), roughness=0.86)
    m_gold = make_mat("mat_banner_gold_bronze", (0.82, 0.62, 0.20), roughness=0.36, metallic=0.60)
    mats = [m_sand, m_sand_dk, m_timber, m_cloth, m_cloth_dk, m_gold]
    bm = bmesh.new()

    # Low octagonal sandstone base (z=0..0.28m)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 0.08)), 0.30, 0.27, 0.16, segs=8, mat_idx=0)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 0.22)), 0.21, 0.18, 0.12, segs=8, mat_idx=1)

    # Tall timber pole (z=0.24..3.24m)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 1.74)), 0.092, 0.072, 3.00, segs=8, mat_idx=2)

    # Gold-bronze base collar, mid band, crossbar bracket, and top finial (reaching z=3.40m)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 0.31)), 0.112, 0.106, 0.07, segs=8, mat_idx=5)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 1.55)), 0.098, 0.098, 0.06, segs=8, mat_idx=5)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 2.98)), 0.102, 0.102, 0.10, segs=8, mat_idx=5)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 3.24)), 0.105, 0.115, 0.06, segs=8, mat_idx=5)
    add_xform_cyl(bm, Matrix.Translation((0.0, 0.0, 3.33)), 0.085, 0.008, 0.14, segs=4, mat_idx=5)

    # Forward-offset horizontal crossbar (y=-0.12m, z=2.98m) with sturdy bronze T-bracket
    bar_y = -0.12
    bar_z = 2.98
    add_xform_box(bm, Matrix.Translation((0.0, bar_y * 0.5, bar_z)), (0.09, 0.16, 0.08), mat_idx=5)
    add_xform_cyl(
        bm,
        Matrix.Translation((0.0, bar_y, bar_z)) @ Matrix.Rotation(math.pi * 0.5, 4, 'Y'),
        0.045, 0.045, 1.16, segs=8, mat_idx=2,
    )
    # Gold-bronze crossbar end finials and banner hanging rings
    for sx in (-0.60, 0.60):
        add_xform_cyl(
            bm,
            Matrix.Translation((sx, bar_y, bar_z)) @ Matrix.Rotation(math.pi * 0.5, 4, 'Y'),
            0.068, 0.025, 0.10, segs=6, mat_idx=5,
        )
    for rx in (-0.36, 0.0, 0.36):
        add_xform_box(bm, Matrix.Translation((rx, bar_y, bar_z - 0.04)), (0.05, 0.075, 0.09), mat_idx=5)

    # Bright orange-red swallowtail cloth banner (0.88, 0.24, 0.09) with gold-bronze trim
    # Built as segmented solid cloth panels with a gentle wind billow in -Y and swallowtail V-notch
    z_top = 2.91
    z_notch_start = 1.46
    z_tip = 0.96
    rows = 6
    cloth_thick = 0.028

    def banner_wave_y(z_val):
        t = (z_top - z_val) / (z_top - z_tip)
        return bar_y - 0.05 * math.sin(t * math.pi * 1.15) - 0.04 * (t ** 1.4)

    def banner_half_w(z_val):
        t = (z_top - z_val) / (z_top - z_notch_start)
        return 0.40 - 0.035 * max(0.0, min(1.0, t))

    # Main rectangular upper banner body (z_top down to z_notch_start)
    for i in range(rows):
        t0 = i / float(rows)
        t1 = (i + 1) / float(rows)
        za = z_top - t0 * (z_top - z_notch_start)
        zb = z_top - t1 * (z_top - z_notch_start)
        wa = banner_half_w(za)
        wb = banner_half_w(zb)
        ya = banner_wave_y(za)
        yb = banner_wave_y(zb)

        p0 = Vector((-wa, ya, za))
        p1 = Vector((wa, ya, za))
        p2 = Vector((wb, yb, zb))
        p3 = Vector((-wb, yb, zb))
        add_quad_slab(bm, p0, p1, p2, p3, cloth_thick, mat_idx=3)

        # Gold-bronze side border strips along left & right edges
        trim_w = 0.055
        add_quad_slab(
            bm,
            Vector((-wa - 0.008, ya, za)),
            Vector((-wa + trim_w, ya, za)),
            Vector((-wb + trim_w, yb, zb)),
            Vector((-wb - 0.008, yb, zb)),
            cloth_thick + 0.012,
            mat_idx=5,
        )
        add_quad_slab(
            bm,
            Vector((wa - trim_w, ya, za)),
            Vector((wa + 0.008, ya, za)),
            Vector((wb + 0.008, yb, zb)),
            Vector((wb - trim_w, yb, zb)),
            cloth_thick + 0.012,
            mat_idx=5,
        )

    # Swallowtail bottom forks (left & right tails dropping to z_tip, V-notch at x=0, z=z_notch_start)
    y_ns = banner_wave_y(z_notch_start)
    y_tp = banner_wave_y(z_tip)
    w_ns = banner_half_w(z_notch_start)
    w_tp = 0.34
    for sgn in (-1.0, 1.0):
        outer_top = Vector((sgn * w_ns, y_ns, z_notch_start))
        inner_top = Vector((0.0, y_ns, z_notch_start))
        inner_bot = Vector((sgn * 0.14, y_tp + 0.01, z_tip + 0.12))
        outer_bot = Vector((sgn * w_tp, y_tp, z_tip))
        if sgn < 0:
            add_quad_slab(bm, outer_top, inner_top, inner_bot, outer_bot, cloth_thick, mat_idx=3)
            # Outer & inner gold-bronze swallowtail trim
            add_quad_slab(
                bm,
                Vector((-w_ns - 0.008, y_ns, z_notch_start)),
                Vector((-w_ns + 0.055, y_ns, z_notch_start)),
                Vector((-w_tp + 0.055, y_tp, z_tip)),
                Vector((-w_tp - 0.008, y_tp, z_tip)),
                cloth_thick + 0.012,
                mat_idx=5,
            )
            add_quad_slab(
                bm,
                Vector((0.0, y_ns, z_notch_start)),
                Vector((-0.05, y_ns, z_notch_start)),
                Vector((-0.19, y_tp + 0.01, z_tip + 0.12)),
                Vector((-0.14, y_tp + 0.01, z_tip + 0.12)),
                cloth_thick + 0.012,
                mat_idx=5,
            )
        else:
            add_quad_slab(bm, inner_top, outer_top, outer_bot, inner_bot, cloth_thick, mat_idx=3)
            add_quad_slab(
                bm,
                Vector((w_ns - 0.055, y_ns, z_notch_start)),
                Vector((w_ns + 0.008, y_ns, z_notch_start)),
                Vector((w_tp + 0.008, y_tp, z_tip)),
                Vector((w_tp - 0.055, y_tp, z_tip)),
                cloth_thick + 0.012,
                mat_idx=5,
            )
            add_quad_slab(
                bm,
                Vector((0.05, y_ns, z_notch_start)),
                Vector((0.0, y_ns, z_notch_start)),
                Vector((0.14, y_tp + 0.01, z_tip + 0.12)),
                Vector((0.19, y_tp + 0.01, z_tip + 0.12)),
                cloth_thick + 0.012,
                mat_idx=5,
            )

    # Top gold-bronze header band + central Main-Route diamond/pyramid emblem
    add_xform_box(bm, Matrix.Translation((0.0, banner_wave_y(z_top), z_top - 0.03)), (0.83, 0.05, 0.075), mat_idx=5)
    emblem_z = 2.24
    emblem_y = banner_wave_y(emblem_z)
    add_xform_box(
        bm,
        Matrix.Translation((0.0, emblem_y, emblem_z)) @ Matrix.Rotation(math.pi * 0.25, 4, 'Y'),
        (0.32, 0.048, 0.32),
        mat_idx=5,
    )
    add_xform_box(
        bm,
        Matrix.Translation((0.0, emblem_y, emblem_z)) @ Matrix.Rotation(math.pi * 0.25, 4, 'Y'),
        (0.18, 0.058, 0.18),
        mat_idx=4,
    )

    finalize_export("desert_waymarker_banner", bm, mats)


def main():
    build_desert_signpost()
    build_desert_waymarker_banner()
    print("✓ Built both Desert V3 wayfinding .glb models")


if __name__ == "__main__":
    main()
