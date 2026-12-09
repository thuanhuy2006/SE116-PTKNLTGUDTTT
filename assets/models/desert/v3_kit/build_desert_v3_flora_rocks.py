"""
Blender 5.2 Low-Poly Flora, Rocks & Ruin Kit Generator
Outputs 12 faceted low-poly .glb assets into assets/models/desert/v3_kit/

Blender 5.2 API rules:
- No mesh.use_auto_smooth
- For flat shading: poly.use_smooth = False
- Principled BSDF: "Base Color", "Roughness", do not access "Specular"
- Pivot (0, 0, 0) at mesh base (min_z = 0 in Blender -> min_y = 0 in Godot)
- Export with use_selection=True, export_apply=True, export_yup=True
"""

import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix, Euler


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_or_create_material(name, base_color, roughness=0.85):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name=name)
        mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (
            base_color[0],
            base_color[1],
            base_color[2],
            1.0,
        )
        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.25
    return mat


def set_flat_shading(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = False


def adjust_pivot_to_bottom(obj, center_xy=True):
    # Ensure min_z is at 0.0 and optionally center X and Y at 0
    bbox = [Vector(b) for b in obj.bound_box]
    min_z = min(b.z for b in bbox)
    min_x = min(b.x for b in bbox)
    max_x = max(b.x for b in bbox)
    min_y = min(b.y for b in bbox)
    max_y = max(b.y for b in bbox)

    offset_z = -min_z
    offset_x = -((min_x + max_x) * 0.5) if center_xy else 0.0
    offset_y = -((min_y + max_y) * 0.5) if center_xy else 0.0

    # Shift all mesh vertices
    for v in obj.data.vertices:
        v.co.z += offset_z
        v.co.x += offset_x
        v.co.y += offset_y
    obj.data.update()


def export_glb(obj, filepath):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    set_flat_shading(obj)
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported: {filepath}")


# =============================================================================
# 1. palm_curved.glb & 2. palm_twin.glb helpers
# =============================================================================

def build_palm_trunk(bm, height=4.3, segments=9, sides=6, lean_x=0.55, lean_y=0.15, base_r=0.28, top_r=0.16, mat_bark_idx=0, mat_ring_idx=1):
    rings = []
    for i in range(segments + 1):
        t = i / float(segments)
        z = t * height
        cx = lean_x * (t ** 1.6)
        cy = lean_y * math.sin(t * math.pi)
        r = base_r * (1.0 - t) + top_r * t

        verts = []
        for s in range(sides):
            angle = s * (2.0 * math.pi / sides)
            vx = cx + r * math.cos(angle)
            vy = cy + r * math.sin(angle)
            verts.append(bm.verts.new(Vector((vx, vy, z))))
        rings.append((verts, Vector((cx, cy, z)), r))

    # Connect segments with faces
    for i in range(segments):
        r1, c1, rad1 = rings[i]
        r2, c2, rad2 = rings[i + 1]
        for s in range(sides):
            s_next = (s + 1) % sides
            face = bm.faces.new([r1[s], r1[s_next], r2[s_next], r2[s]])
            face.material_index = mat_bark_idx

        # Ring collar at segment top (except crown)
        if i < segments - 1:
            z_ring = (r2[0].co.z + r1[0].co.z * 0.2) / 1.2
            c_ring = c2
            ring_r = rad2 * 1.18
            ring_verts = []
            for s in range(sides):
                angle = s * (2.0 * math.pi / sides)
                vx = c_ring.x + ring_r * math.cos(angle)
                vy = c_ring.y + ring_r * math.sin(angle)
                ring_verts.append(bm.verts.new(Vector((vx, vy, z_ring))))
            for s in range(sides):
                s_next = (s + 1) % sides
                f_ring = bm.faces.new([r2[s], r2[s_next], ring_verts[s_next], ring_verts[s]])
                f_ring.material_index = mat_ring_idx

    # Cap base
    bottom_verts = [r[0] for r in [rings[0][0]]]
    bm.faces.new(list(reversed(rings[0][0]))).material_index = mat_bark_idx

    crown_center = rings[-1][1]
    return crown_center


def build_palm_frond(bm, crown_pos, angle, length=2.1, curve_drop=0.85, width_max=0.36, steps=6, mat_idx=2):
    # Creates an arched faceted palm leaf blade
    dir_x = math.cos(angle)
    dir_y = math.sin(angle)
    perp_x = -dir_y
    perp_y = dir_x

    spine_verts = []
    left_verts = []
    right_verts = []

    for i in range(steps + 1):
        t = i / float(steps)
        # horizontal distance
        horiz = length * t
        # arch height: goes up initially, then curves downward
        arch = 0.55 * math.sin(t * math.pi * 0.8) - curve_drop * (t ** 1.8)
        w = width_max * math.sin(t * math.pi) * (1.0 if t < 0.9 else (1.0 - t) * 10.0)

        cx = crown_pos.x + dir_x * horiz
        cy = crown_pos.y + dir_y * horiz
        cz = crown_pos.z + arch

        # Crease down the middle of the leaf
        v_spine = bm.verts.new(Vector((cx, cy, cz + 0.05 * (1.0 - t))))
        v_left = bm.verts.new(Vector((cx + perp_x * w * 0.5, cy + perp_y * w * 0.5, cz)))
        v_right = bm.verts.new(Vector((cx - perp_x * w * 0.5, cy - perp_y * w * 0.5, cz)))

        spine_verts.append(v_spine)
        left_verts.append(v_left)
        right_verts.append(v_right)

    for i in range(steps):
        # Left half of blade
        f_left = bm.faces.new([spine_verts[i], spine_verts[i+1], left_verts[i+1], left_verts[i]])
        f_left.material_index = mat_idx
        # Right half of blade
        f_right = bm.faces.new([spine_verts[i], right_verts[i], right_verts[i+1], spine_verts[i+1]])
        f_right.material_index = mat_idx


def build_coconuts(bm, crown_pos, count=3, radius=0.11, mat_idx=3):
    # Add small faceted coconuts clustered just below crown
    for i in range(count):
        ang = i * (2.0 * math.pi / count) + 0.3
        dist = 0.22
        cx = crown_pos.x + dist * math.cos(ang)
        cy = crown_pos.y + dist * math.sin(ang)
        cz = crown_pos.z - 0.16

        # Faceted octahedron
        top = bm.verts.new(Vector((cx, cy, cz + radius)))
        bot = bm.verts.new(Vector((cx, cy, cz - radius)))
        eq = []
        for s in range(5):
            a = s * (2.0 * math.pi / 5)
            vx = cx + radius * 0.85 * math.cos(a)
            vy = cy + radius * 0.85 * math.sin(a)
            eq.append(bm.verts.new(Vector((vx, vy, cz))))
        for s in range(5):
            s_next = (s + 1) % 5
            bm.faces.new([top, eq[s], eq[s_next]]).material_index = mat_idx
            bm.faces.new([bot, eq[s_next], eq[s]]).material_index = mat_idx


def build_palm_curved_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("palm_curved")
    bm = bmesh.new()

    crown = build_palm_trunk(
        bm, height=4.3, segments=9, sides=6, lean_x=0.55, lean_y=0.18,
        base_r=0.28, top_r=0.16, mat_bark_idx=0, mat_ring_idx=1
    )

    # 7 palm fronds
    frond_count = 7
    for i in range(frond_count):
        ang = i * (2.0 * math.pi / frond_count) + (0.15 if i % 2 == 0 else -0.1)
        length = 2.05 + 0.15 * math.sin(i * 1.5)
        build_palm_frond(bm, crown, ang, length=length, curve_drop=0.85, width_max=0.38, steps=6, mat_idx=2)

    build_coconuts(bm, crown, count=3, radius=0.11, mat_idx=3)

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("PalmCurved", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_palm_bark", (0.43, 0.28, 0.16), 0.90))
    obj.data.materials.append(get_or_create_material("mat_palm_ring", (0.30, 0.20, 0.11), 0.95))
    obj.data.materials.append(get_or_create_material("mat_palm_frond", (0.20, 0.45, 0.18), 0.75))
    obj.data.materials.append(get_or_create_material("mat_coconut", (0.32, 0.21, 0.12), 0.80))

    adjust_pivot_to_bottom(obj, center_xy=False)
    export_glb(obj, filepath)


def build_palm_twin_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("palm_twin")
    bm = bmesh.new()

    # Main tall trunk
    crown1 = build_palm_trunk(
        bm, height=4.8, segments=10, sides=6, lean_x=0.65, lean_y=0.25,
        base_r=0.30, top_r=0.17, mat_bark_idx=0, mat_ring_idx=1
    )
    for i in range(7):
        ang = i * (2.0 * math.pi / 7) + 0.2
        build_palm_frond(bm, crown1, ang, length=2.15, curve_drop=0.9, width_max=0.38, steps=6, mat_idx=2)
    build_coconuts(bm, crown1, count=3, radius=0.11, mat_idx=3)

    # Shorter diverging trunk
    crown2 = build_palm_trunk(
        bm, height=3.1, segments=7, sides=6, lean_x=-0.50, lean_y=-0.25,
        base_r=0.24, top_r=0.14, mat_bark_idx=0, mat_ring_idx=1
    )
    for i in range(6):
        ang = i * (2.0 * math.pi / 6) + 0.4
        build_palm_frond(bm, crown2, ang, length=1.75, curve_drop=0.75, width_max=0.34, steps=5, mat_idx=2)
    build_coconuts(bm, crown2, count=2, radius=0.10, mat_idx=3)

    # Base mound / buttress connecting both
    mound_verts = []
    for s in range(8):
        ang = s * (2.0 * math.pi / 8)
        vx = 0.55 * math.cos(ang)
        vy = 0.45 * math.sin(ang)
        mound_verts.append(bm.verts.new(Vector((vx, vy, 0.0))))
    top_mound = bm.verts.new(Vector((0.0, 0.0, 0.35)))
    for s in range(8):
        s_next = (s + 1) % 8
        f = bm.faces.new([top_mound, mound_verts[s], mound_verts[s_next]])
        f.material_index = 0
    bm.faces.new(list(reversed(mound_verts))).material_index = 0

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("PalmTwin", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_palm_bark", (0.43, 0.28, 0.16), 0.90))
    obj.data.materials.append(get_or_create_material("mat_palm_ring", (0.30, 0.20, 0.11), 0.95))
    obj.data.materials.append(get_or_create_material("mat_palm_frond", (0.20, 0.45, 0.18), 0.75))
    obj.data.materials.append(get_or_create_material("mat_coconut", (0.32, 0.21, 0.12), 0.80))

    adjust_pivot_to_bottom(obj, center_xy=False)
    export_glb(obj, filepath)


# =============================================================================
# 3. cactus_saguaro.glb
# =============================================================================

def build_ribbed_cylinder(bm, center_start, center_end, r_outer, r_inner, ribs=8, steps=8, mat_body=0, cap_start=True, cap_end=True):
    rings = []
    p0 = Vector(center_start)
    p1 = Vector(center_end)
    axis = (p1 - p0)
    length = axis.length
    if length < 0.0001:
        return []
    axis_dir = axis.normalized()

    # Create orthonormal basis
    up = Vector((0, 0, 1)) if abs(axis_dir.z) < 0.9 else Vector((0, 1, 0))
    right = axis_dir.cross(up).normalized()
    forward = right.cross(axis_dir).normalized()

    total_verts_per_ring = ribs * 2
    for step in range(steps + 1):
        t = step / float(steps)
        curr_center = p0 + axis * t
        ring = []
        for k in range(total_verts_per_ring):
            ang = k * (2.0 * math.pi / total_verts_per_ring)
            r = r_outer if (k % 2 == 0) else r_inner
            vx = curr_center + (right * math.cos(ang) + forward * math.sin(ang)) * r
            ring.append(bm.verts.new(vx))
        rings.append(ring)

    for step in range(steps):
        r1 = rings[step]
        r2 = rings[step + 1]
        for k in range(total_verts_per_ring):
            k_next = (k + 1) % total_verts_per_ring
            face = bm.faces.new([r1[k], r1[k_next], r2[k_next], r2[k]])
            face.material_index = mat_body

    if cap_start:
        bm.faces.new(list(reversed(rings[0]))).material_index = mat_body
    if cap_end:
        bm.faces.new(rings[-1]).material_index = mat_body

    return rings


def build_blossom_bud(bm, pos, radius=0.12, mat_blossom=1):
    # A faceted flower blossom bud
    top = bm.verts.new(pos + Vector((0, 0, radius * 1.2)))
    bot = bm.verts.new(pos)
    ring = []
    for s in range(6):
        ang = s * (2.0 * math.pi / 6)
        r = radius * (1.1 if s % 2 == 0 else 0.8)
        vx = pos.x + r * math.cos(ang)
        vy = pos.y + r * math.sin(ang)
        vz = pos.z + radius * 0.5
        ring.append(bm.verts.new(Vector((vx, vy, vz))))
    for s in range(6):
        s_next = (s + 1) % 6
        bm.faces.new([top, ring[s], ring[s_next]]).material_index = mat_blossom
        bm.faces.new([bot, ring[s_next], ring[s]]).material_index = mat_blossom


def build_cactus_saguaro_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("cactus_saguaro")
    bm = bmesh.new()

    # Main trunk: 4.2m tall, 8 ribs
    trunk_rings = build_ribbed_cylinder(
        bm, (0, 0, 0), (0, 0, 4.0), r_outer=0.34, r_inner=0.27,
        ribs=8, steps=10, mat_body=0, cap_start=True, cap_end=False
    )
    # Rounded dome top
    top_tip = bm.verts.new(Vector((0, 0, 4.2)))
    last_ring = trunk_rings[-1]
    for k in range(len(last_ring)):
        k_next = (k + 1) % len(last_ring)
        bm.faces.new([top_tip, last_ring[k], last_ring[k_next]]).material_index = 0
    build_blossom_bud(bm, Vector((0, 0, 4.2)), radius=0.12, mat_blossom=1)

    # Arm 1: branch right (+X), elbow up
    arm1_horiz = build_ribbed_cylinder(
        bm, (0.15, 0, 1.9), (0.75, 0, 1.9), r_outer=0.21, r_inner=0.17,
        ribs=6, steps=3, mat_body=0, cap_start=False, cap_end=False
    )
    arm1_vert = build_ribbed_cylinder(
        bm, (0.75, 0, 1.9), (0.75, 0, 3.2), r_outer=0.20, r_inner=0.16,
        ribs=6, steps=5, mat_body=0, cap_start=False, cap_end=False
    )
    arm1_tip = bm.verts.new(Vector((0.75, 0, 3.32)))
    for k in range(len(arm1_vert[-1])):
        kn = (k + 1) % len(arm1_vert[-1])
        bm.faces.new([arm1_tip, arm1_vert[-1][k], arm1_vert[-1][kn]]).material_index = 0
    build_blossom_bud(bm, Vector((0.75, 0, 3.32)), radius=0.09, mat_blossom=1)

    # Arm 2: branch left (-X, +Y), elbow up
    arm2_horiz = build_ribbed_cylinder(
        bm, (-0.15, 0.08, 2.4), (-0.72, 0.15, 2.4), r_outer=0.20, r_inner=0.16,
        ribs=6, steps=3, mat_body=0, cap_start=False, cap_end=False
    )
    arm2_vert = build_ribbed_cylinder(
        bm, (-0.72, 0.15, 2.4), (-0.72, 0.15, 3.7), r_outer=0.19, r_inner=0.15,
        ribs=6, steps=5, mat_body=0, cap_start=False, cap_end=False
    )
    arm2_tip = bm.verts.new(Vector((-0.72, 0.15, 3.82)))
    for k in range(len(arm2_vert[-1])):
        kn = (k + 1) % len(arm2_vert[-1])
        bm.faces.new([arm2_tip, arm2_vert[-1][k], arm2_vert[-1][kn]]).material_index = 0
    build_blossom_bud(bm, Vector((-0.72, 0.15, 3.82)), radius=0.09, mat_blossom=1)

    # Arm 3: small front-left stub arm
    arm3_horiz = build_ribbed_cylinder(
        bm, (0.05, -0.15, 1.3), (0.1, -0.45, 1.3), r_outer=0.17, r_inner=0.13,
        ribs=6, steps=2, mat_body=0, cap_start=False, cap_end=False
    )
    arm3_vert = build_ribbed_cylinder(
        bm, (0.1, -0.45, 1.3), (0.1, -0.45, 1.95), r_outer=0.16, r_inner=0.13,
        ribs=6, steps=3, mat_body=0, cap_start=False, cap_end=False
    )
    arm3_tip = bm.verts.new(Vector((0.1, -0.45, 2.05)))
    for k in range(len(arm3_vert[-1])):
        kn = (k + 1) % len(arm3_vert[-1])
        bm.faces.new([arm3_tip, arm3_vert[-1][k], arm3_vert[-1][kn]]).material_index = 0
    build_blossom_bud(bm, Vector((0.1, -0.45, 2.05)), radius=0.08, mat_blossom=1)

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("CactusSaguaro", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_cactus_body", (0.23, 0.35, 0.25), 0.85))
    obj.data.materials.append(get_or_create_material("mat_cactus_blossom", (0.88, 0.48, 0.37), 0.70))

    adjust_pivot_to_bottom(obj, center_xy=False)
    export_glb(obj, filepath)


# =============================================================================
# 4. cactus_cluster.glb
# =============================================================================

def build_barrel_cactus(bm, center_xy, height=1.2, r_mid=0.40, ribs=10, mat_body=0, mat_bud=1):
    cx, cy = center_xy
    steps = 6
    rings = []
    total_verts = ribs * 2
    for s in range(steps + 1):
        t = s / float(steps)
        z = t * height
        # Barrel curve: wider in middle, narrower at base & top
        shape_factor = math.sin(t * math.pi) * 0.4 + 0.6
        r_out = r_mid * shape_factor
        r_in = r_out * 0.82

        ring = []
        for k in range(total_verts):
            ang = k * (2.0 * math.pi / total_verts)
            r = r_out if (k % 2 == 0) else r_in
            ring.append(bm.verts.new(Vector((cx + r * math.cos(ang), cy + r * math.sin(ang), z))))
        rings.append(ring)

    for s in range(steps):
        r1 = rings[s]
        r2 = rings[s + 1]
        for k in range(total_verts):
            kn = (k + 1) % total_verts
            bm.faces.new([r1[k], r1[kn], r2[kn], r2[k]]).material_index = mat_body

    bm.faces.new(list(reversed(rings[0]))).material_index = mat_body

    # Crown cap
    top_v = bm.verts.new(Vector((cx, cy, height + 0.05)))
    for k in range(total_verts):
        kn = (k + 1) % total_verts
        bm.faces.new([top_v, rings[-1][k], rings[-1][kn]]).material_index = mat_body

    # Golden crown tuft
    build_blossom_bud(bm, Vector((cx, cy, height + 0.05)), radius=r_mid * 0.32, mat_blossom=mat_bud)


def build_cactus_cluster_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("cactus_cluster")
    bm = bmesh.new()

    # 3 barrel cacti
    build_barrel_cactus(bm, (0.05, -0.05), height=1.22, r_mid=0.42, ribs=10, mat_body=0, mat_bud=1)
    build_barrel_cactus(bm, (-0.38, 0.22), height=0.88, r_mid=0.32, ribs=8, mat_body=0, mat_bud=1)
    build_barrel_cactus(bm, (0.35, 0.28), height=0.62, r_mid=0.25, ribs=8, mat_body=0, mat_bud=1)

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("CactusCluster", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_barrel_body", (0.25, 0.38, 0.24), 0.85))
    obj.data.materials.append(get_or_create_material("mat_golden_tuft", (0.91, 0.77, 0.41), 0.70))

    adjust_pivot_to_bottom(obj, center_xy=True)
    export_glb(obj, filepath)


# =============================================================================
# 5. cactus_prickly.glb
# =============================================================================

def build_prickly_pad(bm, matrix_tf, width=0.34, height=0.46, thickness=0.08, mat_pad=0):
    # Creates a flattened faceted 8-sided oval pad
    front_verts = []
    back_verts = []
    sides = 8
    half_th = thickness * 0.5
    for s in range(sides):
        ang = s * (2.0 * math.pi / sides)
        lx = (width * 0.5) * math.cos(ang)
        lz = (height * 0.5) * math.sin(ang)
        p_front = matrix_tf @ Vector((lx, half_th, lz))
        p_back = matrix_tf @ Vector((lx, -half_th, lz))
        front_verts.append(bm.verts.new(p_front))
        back_verts.append(bm.verts.new(p_back))

    # Center vertices for pinched dome
    c_front = bm.verts.new(matrix_tf @ Vector((0, half_th * 1.3, 0)))
    c_back = bm.verts.new(matrix_tf @ Vector((0, -half_th * 1.3, 0)))

    for s in range(sides):
        sn = (s + 1) % sides
        # Front pie
        bm.faces.new([c_front, front_verts[s], front_verts[sn]]).material_index = mat_pad
        # Back pie
        bm.faces.new([c_back, back_verts[sn], back_verts[s]]).material_index = mat_pad
        # Rim
        bm.faces.new([front_verts[s], front_verts[sn], back_verts[sn], back_verts[s]]).material_index = mat_pad

    # Return top edge position for fruit attachment
    top_pos = matrix_tf @ Vector((0, 0, height * 0.5))
    return top_pos


def build_cactus_prickly_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("cactus_prickly")
    bm = bmesh.new()

    fruit_positions = []

    # Pad 0: base
    m0 = Matrix.Translation(Vector((0, 0, 0.28)))
    build_prickly_pad(bm, m0, width=0.36, height=0.50, thickness=0.09, mat_pad=0)

    # Pad 1: upper right
    m1 = Matrix.Translation(Vector((0.22, 0.02, 0.65))) @ Euler((0.1, 0.35, 0.15)).to_matrix().to_4x4()
    p1_top = build_prickly_pad(bm, m1, width=0.34, height=0.46, thickness=0.08, mat_pad=0)

    # Pad 2: upper left
    m2 = Matrix.Translation(Vector((-0.20, -0.03, 0.62))) @ Euler((-0.15, -0.40, -0.2)).to_matrix().to_4x4()
    p2_top = build_prickly_pad(bm, m2, width=0.33, height=0.45, thickness=0.08, mat_pad=0)

    # Pad 3: top right
    m3 = Matrix.Translation(Vector((0.36, 0.08, 1.02))) @ Euler((0.2, 0.2, 0.3)).to_matrix().to_4x4()
    p3_top = build_prickly_pad(bm, m3, width=0.30, height=0.42, thickness=0.07, mat_pad=0)
    fruit_positions.append(p3_top)

    # Pad 4: far right branch
    m4 = Matrix.Translation(Vector((0.55, -0.05, 0.85))) @ Euler((-0.2, 0.65, 0.1)).to_matrix().to_4x4()
    p4_top = build_prickly_pad(bm, m4, width=0.28, height=0.38, thickness=0.07, mat_pad=0)
    fruit_positions.append(p4_top)

    # Pad 5: top left
    m5 = Matrix.Translation(Vector((-0.32, -0.06, 1.00))) @ Euler((-0.1, -0.25, -0.3)).to_matrix().to_4x4()
    p5_top = build_prickly_pad(bm, m5, width=0.31, height=0.42, thickness=0.07, mat_pad=0)
    fruit_positions.append(p5_top)

    # Pad 6: far left branch
    m6 = Matrix.Translation(Vector((-0.52, 0.06, 0.82))) @ Euler((0.2, -0.60, -0.1)).to_matrix().to_4x4()
    p6_top = build_prickly_pad(bm, m6, width=0.27, height=0.36, thickness=0.07, mat_pad=0)
    fruit_positions.append(p6_top)

    # Pad 7: center top crowning
    m7 = Matrix.Translation(Vector((0.02, 0.02, 1.15))) @ Euler((0.05, 0.05, 0.0)).to_matrix().to_4x4()
    p7_top = build_prickly_pad(bm, m7, width=0.29, height=0.40, thickness=0.07, mat_pad=0)
    fruit_positions.append(p7_top)

    # Coral fruits on top edges
    for fpos in fruit_positions:
        # 1-2 fruits per tip
        for sub in [-0.08, 0.08]:
            fx = fpos.x + sub
            fy = fpos.y
            fz = fpos.z + 0.04
            build_blossom_bud(bm, Vector((fx, fy, fz)), radius=0.045, mat_blossom=1)

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("CactusPrickly", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_prickly_pad", (0.28, 0.45, 0.30), 0.85))
    obj.data.materials.append(get_or_create_material("mat_prickly_fruit", (0.85, 0.31, 0.20), 0.70))

    adjust_pivot_to_bottom(obj, center_xy=True)
    export_glb(obj, filepath)


# =============================================================================
# 6. agave.glb
# =============================================================================

def build_agave_leaf(bm, angle, length=0.72, width_base=0.22, height_rise=0.45, tip_drop=0.35, mat_leaf=0, mat_thorn=1):
    # Cupped V-shape succulent leaf
    dir_x = math.cos(angle)
    dir_y = math.sin(angle)
    perp_x = -dir_y
    perp_y = dir_x

    steps = 5
    keel_verts = []
    left_verts = []
    right_verts = []

    for i in range(steps + 1):
        t = i / float(steps)
        horiz = length * (t ** 0.9)
        # Leaf curves outwards and bends
        z = 0.04 + height_rise * t - tip_drop * (t ** 2.2)
        w = width_base * (1.0 - t * 0.92)

        cx = dir_x * horiz
        cy = dir_y * horiz

        # V-keel lower than edges
        v_keel = bm.verts.new(Vector((cx, cy, z)))
        v_left = bm.verts.new(Vector((cx + perp_x * w * 0.5, cy + perp_y * w * 0.5, z + 0.06 * (1.0 - t))))
        v_right = bm.verts.new(Vector((cx - perp_x * w * 0.5, cy - perp_y * w * 0.5, z + 0.06 * (1.0 - t))))

        keel_verts.append(v_keel)
        left_verts.append(v_left)
        right_verts.append(v_right)

    for i in range(steps):
        mat = mat_thorn if (i == steps - 1) else mat_leaf
        bm.faces.new([keel_verts[i], keel_verts[i+1], left_verts[i+1], left_verts[i]]).material_index = mat
        bm.faces.new([keel_verts[i], right_verts[i], right_verts[i+1], keel_verts[i+1]]).material_index = mat
        # Top cupped face
        bm.faces.new([left_verts[i], left_verts[i+1], right_verts[i+1], right_verts[i]]).material_index = mat

    # Base cap
    bm.faces.new([keel_verts[0], right_verts[0], left_verts[0]]).material_index = mat_leaf


def build_agave_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("agave")
    bm = bmesh.new()

    # Outer rosette tier: 8 leaves (wider, curving down towards sand)
    for i in range(8):
        ang = i * (2.0 * math.pi / 8) + 0.1
        build_agave_leaf(bm, ang, length=0.72, width_base=0.22, height_rise=0.45, tip_drop=0.35, mat_leaf=0, mat_thorn=1)

    # Inner rosette tier: 6 leaves (taller, more upright, reaching ~0.95-1.0m)
    for i in range(6):
        ang = i * (2.0 * math.pi / 6) + 0.35
        build_agave_leaf(bm, ang, length=0.48, width_base=0.18, height_rise=0.98, tip_drop=0.08, mat_leaf=0, mat_thorn=1)

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Agave", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_agave_blade", (0.29, 0.48, 0.35), 0.85))
    obj.data.materials.append(get_or_create_material("mat_agave_thorn", (0.43, 0.21, 0.14), 0.90))

    adjust_pivot_to_bottom(obj, center_xy=True)
    export_glb(obj, filepath)


# =============================================================================
# 7. dead_tree.glb
# =============================================================================

def build_branch_limb(bm, p_start, p_end, r_start, r_end, sides=5, steps=3, mat_idx=0):
    p0 = Vector(p_start)
    p1 = Vector(p_end)
    axis = p1 - p0
    axis_dir = axis.normalized()
    up = Vector((0, 0, 1)) if abs(axis_dir.z) < 0.9 else Vector((0, 1, 0))
    right = axis_dir.cross(up).normalized()
    forward = right.cross(axis_dir).normalized()

    rings = []
    for step in range(steps + 1):
        t = step / float(steps)
        r = r_start * (1.0 - t) + r_end * t
        curr_p = p0 + axis * t
        ring = []
        for s in range(sides):
            ang = s * (2.0 * math.pi / sides)
            vx = curr_p + (right * math.cos(ang) + forward * math.sin(ang)) * r
            ring.append(bm.verts.new(vx))
        rings.append(ring)

    for step in range(steps):
        r1 = rings[step]
        r2 = rings[step + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new([r1[s], r1[sn], r2[sn], r2[s]]).material_index = mat_idx

    # End cap pointed tip
    tip_v = bm.verts.new(p1 + axis_dir * (r_end * 1.5))
    for s in range(sides):
        sn = (s + 1) % sides
        bm.faces.new([tip_v, rings[-1][s], rings[-1][sn]]).material_index = mat_idx

    return rings


def build_dead_tree_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("dead_tree")
    bm = bmesh.new()

    # Gnarled twisted trunk
    trunk_rings = []
    trunk_pts = [
        (Vector((0.0, 0.0, 0.0)), 0.35),
        (Vector((0.08, 0.04, 0.5)), 0.30),
        (Vector((0.15, -0.05, 1.0)), 0.25),
        (Vector((0.05, 0.08, 1.6)), 0.22),
    ]
    for pt, r in trunk_pts:
        ring = []
        for s in range(6):
            ang = s * (2.0 * math.pi / 6)
            vx = pt.x + r * math.cos(ang)
            vy = pt.y + r * math.sin(ang)
            vz = pt.z
            ring.append(bm.verts.new(Vector((vx, vy, vz))))
        trunk_rings.append(ring)

    for i in range(len(trunk_rings) - 1):
        r1 = trunk_rings[i]
        r2 = trunk_rings[i + 1]
        for s in range(6):
            sn = (s + 1) % 6
            bm.faces.new([r1[s], r1[sn], r2[sn], r2[s]]).material_index = 0

    bm.faces.new(list(reversed(trunk_rings[0]))).material_index = 0

    fork_pos = trunk_pts[-1][0]

    # Branch 1 (tallest, right forward)
    build_branch_limb(bm, fork_pos, Vector((0.6, 0.4, 2.5)), 0.16, 0.10, sides=5, steps=3, mat_idx=0)
    build_branch_limb(bm, Vector((0.6, 0.4, 2.5)), Vector((0.95, 0.55, 3.35)), 0.10, 0.03, sides=4, steps=3, mat_idx=0)
    build_branch_limb(bm, Vector((0.6, 0.4, 2.5)), Vector((0.45, 0.75, 3.0)), 0.07, 0.02, sides=4, steps=2, mat_idx=0)

    # Branch 2 (left, high)
    build_branch_limb(bm, fork_pos, Vector((-0.55, 0.2, 2.3)), 0.15, 0.09, sides=5, steps=3, mat_idx=0)
    build_branch_limb(bm, Vector((-0.55, 0.2, 2.3)), Vector((-0.9, 0.35, 2.95)), 0.09, 0.03, sides=4, steps=3, mat_idx=0)

    # Branch 3 (rear right)
    build_branch_limb(bm, fork_pos, Vector((0.2, -0.65, 2.2)), 0.14, 0.08, sides=5, steps=3, mat_idx=0)
    build_branch_limb(bm, Vector((0.2, -0.65, 2.2)), Vector((0.35, -0.95, 2.65)), 0.08, 0.02, sides=4, steps=2, mat_idx=0)

    # Branch 4 (crooked low branch extending far left-rear)
    build_branch_limb(bm, fork_pos, Vector((-0.6, -0.4, 1.8)), 0.13, 0.07, sides=5, steps=2, mat_idx=0)
    build_branch_limb(bm, Vector((-0.6, -0.4, 1.8)), Vector((-0.85, -0.65, 1.95)), 0.07, 0.02, sides=4, steps=2, mat_idx=0)

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("DeadTree", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_dead_wood", (0.55, 0.48, 0.41), 0.95))

    adjust_pivot_to_bottom(obj, center_xy=True)
    export_glb(obj, filepath)


# =============================================================================
# 8. desert_shrub.glb
# =============================================================================

def build_faceted_cluster(bm, center, size_vec, mat_idx=1):
    # Builds an irregular faceted foliage clump (decimated low-poly volume)
    cx, cy, cz = center
    sx, sy, sz = size_vec
    verts = []
    # 12-vertex faceted cluster
    pts = [
        (0, 0, sz),
        (0, 0, -sz * 0.4),
        (sx, 0, 0),
        (-sx, 0, 0),
        (0, sy, 0),
        (0, -sy, 0),
        (sx * 0.7, sy * 0.7, sz * 0.5),
        (-sx * 0.7, sy * 0.7, sz * 0.5),
        (-sx * 0.7, -sy * 0.7, sz * 0.5),
        (sx * 0.7, -sy * 0.7, sz * 0.5),
        (sx * 0.6, 0, -sz * 0.3),
        (-sx * 0.6, 0, -sz * 0.3),
    ]
    for px, py, pz in pts:
        verts.append(bm.verts.new(Vector((cx + px, cy + py, cz + pz))))

    # Faceted faces
    faces_def = [
        [0, 6, 4], [0, 4, 7], [0, 7, 3], [0, 3, 8],
        [0, 8, 5], [0, 5, 9], [0, 9, 2], [0, 2, 6],
        [1, 4, 6], [1, 7, 4], [1, 3, 7], [1, 8, 3],
        [1, 5, 8], [1, 9, 5], [1, 2, 9], [1, 6, 2],
    ]
    for f in faces_def:
        try:
            bm.faces.new([verts[f[0]], verts[f[1]], verts[f[2]]]).material_index = mat_idx
        except Exception:
            pass


def build_desert_shrub_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("desert_shrub")
    bm = bmesh.new()

    # Twig stems from base
    stems = [
        (Vector((0, 0, 0)), Vector((0.35, 0.15, 0.55)), 0.05, 0.02),
        (Vector((0, 0, 0)), Vector((-0.30, 0.20, 0.60)), 0.05, 0.02),
        (Vector((0, 0, 0)), Vector((0.10, -0.35, 0.50)), 0.04, 0.02),
        (Vector((0, 0, 0)), Vector((-0.25, -0.25, 0.45)), 0.04, 0.02),
        (Vector((0, 0, 0)), Vector((0.0, 0.0, 0.85)), 0.06, 0.02),
    ]
    for s_start, s_end, r1, r2 in stems:
        build_branch_limb(bm, s_start, s_end, r1, r2, sides=4, steps=2, mat_idx=0)

    # Clumps of dry scrub foliage
    clumps = [
        ((0.0, 0.0, 0.90), (0.42, 0.40, 0.35), 1),
        ((0.38, 0.18, 0.65), (0.35, 0.32, 0.30), 2),
        ((-0.35, 0.22, 0.70), (0.36, 0.34, 0.30), 1),
        ((0.15, -0.38, 0.55), (0.32, 0.35, 0.26), 2),
        ((-0.28, -0.28, 0.52), (0.30, 0.30, 0.25), 1),
        ((0.10, 0.32, 0.45), (0.28, 0.26, 0.22), 2),
    ]
    for pos, sz, m_idx in clumps:
        build_faceted_cluster(bm, pos, sz, mat_idx=m_idx)

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("DesertShrub", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_shrub_twig", (0.36, 0.25, 0.16), 0.95))
    obj.data.materials.append(get_or_create_material("mat_shrub_olive", (0.44, 0.43, 0.23), 0.80))
    obj.data.materials.append(get_or_create_material("mat_shrub_ochre", (0.58, 0.49, 0.30), 0.80))

    adjust_pivot_to_bottom(obj, center_xy=True)
    export_glb(obj, filepath)


# =============================================================================
# 9. sandstone_boulder.glb
# =============================================================================

def build_faceted_rock_block(bm, center, size_xyz, strata_angles, mat_main=0, mat_shadow=1):
    # Generates a low-poly sculpted sandstone boulder with chiseled facets
    cx, cy, cz = center
    sx, sy, sz = size_xyz
    # 4 layers of vertices forming faceted strata
    layers = 4
    rings = []
    for l in range(layers):
        t = l / float(layers - 1)
        z = cz - sz * 0.5 + sz * t
        # Width factor
        wf = math.sin(t * math.pi) * 0.45 + 0.55 if (l > 0 and l < layers - 1) else 0.45
        rx = sx * 0.5 * wf
        ry = sy * 0.5 * wf
        ring = []
        sides = 7
        for s in range(sides):
            ang = s * (2.0 * math.pi / sides) + strata_angles[l]
            # Asymmetric facet bump
            bump = 1.0 + 0.15 * math.sin(ang * 3.0) + 0.1 * math.cos(ang * 2.0)
            vx = cx + rx * math.cos(ang) * bump
            vy = cy + ry * math.sin(ang) * bump
            ring.append(bm.verts.new(Vector((vx, vy, z))))
        rings.append(ring)

    for l in range(layers - 1):
        r1 = rings[l]
        r2 = rings[l + 1]
        mat = mat_shadow if (l % 2 == 1) else mat_main
        for s in range(7):
            sn = (s + 1) % 7
            bm.faces.new([r1[s], r1[sn], r2[sn], r2[s]]).material_index = mat

    bm.faces.new(list(reversed(rings[0]))).material_index = mat_shadow
    bm.faces.new(rings[-1]).material_index = mat_main


def build_sandstone_boulder_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("sandstone_boulder")
    bm = bmesh.new()

    # Main boulder: ~2.2m x 1.5m x 2.0m
    build_faceted_rock_block(
        bm, (0.0, 0.0, 1.05), (2.2, 1.5, 2.0),
        [0.0, 0.2, -0.15, 0.1], mat_main=0, mat_shadow=1
    )
    # Flanking wedge slab rock at base
    build_faceted_rock_block(
        bm, (0.85, 0.4, 0.45), (1.1, 0.9, 0.85),
        [0.3, -0.2, 0.1, 0.0], mat_main=0, mat_shadow=1
    )

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SandstoneBoulder", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_sandstone_main", (0.78, 0.54, 0.31), 0.85))
    obj.data.materials.append(get_or_create_material("mat_sandstone_crevice", (0.50, 0.32, 0.16), 0.90))

    adjust_pivot_to_bottom(obj, center_xy=True)
    export_glb(obj, filepath)


# =============================================================================
# 10. sandstone_pillar.glb
# =============================================================================

def build_sandstone_pillar_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("sandstone_pillar")
    bm = bmesh.new()

    # Layered canyon hoodoo pillar: height ~2.8m, width ~1.9m
    # 7 stratified rings with waist and expanded cap
    strata = [
        # (z, r_x, r_y, sides, mat_idx, twist)
        (0.00, 0.92, 0.82, 8, 0, 0.0),    # broad base
        (0.50, 0.85, 0.75, 8, 1, 0.15),   # base plinth
        (1.05, 0.62, 0.55, 7, 0, -0.1),   # narrow waist
        (1.50, 0.82, 0.72, 8, 2, 0.2),    # protruding middle shelf
        (2.00, 0.88, 0.78, 8, 1, -0.05),  # upper hoodoo body
        (2.55, 0.95, 0.85, 8, 0, 0.1),    # expanded hoodoo cap
        (2.80, 0.88, 0.78, 8, 2, 0.1),    # flat weathered plateau top
    ]

    rings = []
    for z, rx, ry, sides, mat, twist in strata:
        ring = []
        for s in range(8):
            ang = s * (2.0 * math.pi / 8) + twist
            bump = 1.0 + 0.08 * math.sin(ang * 4.0)
            vx = rx * math.cos(ang) * bump
            vy = ry * math.sin(ang) * bump
            ring.append(bm.verts.new(Vector((vx, vy, z))))
        rings.append((ring, mat))

    for i in range(len(rings) - 1):
        r1, mat1 = rings[i]
        r2, mat2 = rings[i + 1]
        for s in range(8):
            sn = (s + 1) % 8
            bm.faces.new([r1[s], r1[sn], r2[sn], r2[s]]).material_index = mat1

    bm.faces.new(list(reversed(rings[0][0]))).material_index = 0
    bm.faces.new(rings[-1][0]).material_index = 2

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SandstonePillar", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_pillar_ochre", (0.76, 0.52, 0.29), 0.85))
    obj.data.materials.append(get_or_create_material("mat_pillar_red", (0.62, 0.36, 0.19), 0.90))
    obj.data.materials.append(get_or_create_material("mat_pillar_cream", (0.86, 0.70, 0.48), 0.80))

    adjust_pivot_to_bottom(obj, center_xy=True)
    export_glb(obj, filepath)


# =============================================================================
# 11. sandstone_arch.glb
# =============================================================================

def build_sandstone_arch_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("sandstone_arch")
    bm = bmesh.new()

    # Outer span X: ~8.0m (span X >= 6.5m in test!)
    # Arch top height: ~4.8m (height Y >= 4.0m in test!)
    # Clear opening underneath: span X >= 3.8m, height >= 3.2m
    # Left pillar at x = -3.1, right pillar at x = +3.1

    def build_arch_pillar(bm, center_x, mat_main=0, mat_shadow=1):
        rings = []
        levels = [
            (0.0, 1.25, 1.35, 0.0),
            (1.2, 1.15, 1.25, 0.1),
            (2.4, 1.05, 1.15, -0.08),
            (3.4, 1.10, 1.18, 0.05),
        ]
        for z, rx, ry, tw in levels:
            ring = []
            for s in range(6):
                ang = s * (2.0 * math.pi / 6) + tw
                bump = 1.0 + 0.1 * math.cos(ang * 3.0)
                vx = center_x + rx * math.cos(ang) * bump
                vy = ry * math.sin(ang) * bump
                ring.append(bm.verts.new(Vector((vx, vy, z))))
            rings.append(ring)

        for l in range(len(rings) - 1):
            r1 = rings[l]
            r2 = rings[l + 1]
            mat = mat_shadow if (l % 2 == 1) else mat_main
            for s in range(6):
                sn = (s + 1) % 6
                bm.faces.new([r1[s], r1[sn], r2[sn], r2[s]]).material_index = mat

        bm.faces.new(list(reversed(rings[0]))).material_index = mat_shadow
        return rings[-1]

    top_l = build_arch_pillar(bm, center_x=-3.1, mat_main=0, mat_shadow=1)
    top_r = build_arch_pillar(bm, center_x=3.1, mat_main=0, mat_shadow=1)

    # Spanning arch lintel connecting across x=-4.0 to +4.0
    # Parametric arch cross-sections
    span_steps = 7
    arch_rings = []
    for i in range(span_steps + 1):
        t = i / float(span_steps)
        # x goes from -3.8 to +3.8
        x = -3.8 * (1.0 - t) + 3.8 * t
        # Parabolic underside arch: clearance >= 3.4m at x=0
        norm_x = (x / 3.4)
        clamped_nx = max(-1.0, min(1.0, norm_x))
        under_z = 3.45 * (1.0 - clamped_nx**2)**0.45 + 0.2
        if under_z < 3.25:
            under_z = 3.25
        top_z = 4.80 - 0.25 * (norm_x**2)
        half_width_y = 1.20 - 0.20 * abs(norm_x)

        # Cross section quad: bottom-left, bottom-right, top-right, top-left
        v_bl = bm.verts.new(Vector((x, -half_width_y, under_z)))
        v_br = bm.verts.new(Vector((x, half_width_y, under_z)))
        v_tr = bm.verts.new(Vector((x, half_width_y * 0.9, top_z)))
        v_tl = bm.verts.new(Vector((x, -half_width_y * 0.9, top_z)))
        arch_rings.append([v_bl, v_br, v_tr, v_tl])

    for i in range(span_steps):
        r1 = arch_rings[i]
        r2 = arch_rings[i + 1]
        # Underside face (shadow)
        bm.faces.new([r1[0], r2[0], r2[1], r1[1]]).material_index = 1
        # Front face
        bm.faces.new([r1[1], r2[1], r2[2], r1[2]]).material_index = 0
        # Top face (sunlit)
        bm.faces.new([r1[2], r2[2], r2[3], r1[3]]).material_index = 2
        # Back face
        bm.faces.new([r1[3], r2[3], r2[0], r1[0]]).material_index = 0

    # Cap arch ends
    bm.faces.new(list(reversed(arch_rings[0]))).material_index = 0
    bm.faces.new(arch_rings[-1]).material_index = 0

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SandstoneArch", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_arch_cliff", (0.76, 0.53, 0.32), 0.85))
    obj.data.materials.append(get_or_create_material("mat_arch_under", (0.52, 0.33, 0.18), 0.90))
    obj.data.materials.append(get_or_create_material("mat_arch_sunlit", (0.86, 0.65, 0.42), 0.75))

    adjust_pivot_to_bottom(obj, center_xy=True)
    export_glb(obj, filepath)


# =============================================================================
# 12. ruin_pillar.glb
# =============================================================================

def build_ruin_pillar_asset(filepath):
    clear_scene()
    mesh = bpy.data.meshes.new("ruin_pillar")
    bm = bmesh.new()

    # Height ~3.6m, width ~1.4m
    # 1. Base plinth (octagonal stepped, z=0..0.5)
    plinth_rings = []
    plinth_tiers = [
        (0.00, 0.68, 0.68),
        (0.25, 0.68, 0.68),
        (0.28, 0.58, 0.58),
        (0.50, 0.58, 0.58),
    ]
    for z, rx, ry in plinth_tiers:
        ring = []
        for s in range(8):
            ang = s * (2.0 * math.pi / 8) + (math.pi / 8)
            ring.append(bm.verts.new(Vector((rx * math.cos(ang), ry * math.sin(ang), z))))
        plinth_rings.append(ring)

    for l in range(len(plinth_rings) - 1):
        r1 = plinth_rings[l]
        r2 = plinth_rings[l + 1]
        for s in range(8):
            sn = (s + 1) % 8
            bm.faces.new([r1[s], r1[sn], r2[sn], r2[s]]).material_index = 0
    bm.faces.new(list(reversed(plinth_rings[0]))).material_index = 0

    # 2. Fluted shaft (z=0.5..3.05, 8 fluted facets)
    shaft_rings = []
    shaft_steps = 6
    for step in range(shaft_steps + 1):
        t = step / float(shaft_steps)
        z = 0.50 + t * 2.55
        ring = []
        total_flutes = 16
        for k in range(total_flutes):
            ang = k * (2.0 * math.pi / total_flutes)
            r = 0.44 if (k % 2 == 0) else 0.40  # fluting grooves
            ring.append(bm.verts.new(Vector((r * math.cos(ang), r * math.sin(ang), z))))
        shaft_rings.append(ring)

    for step in range(shaft_steps):
        r1 = shaft_rings[step]
        r2 = shaft_rings[step + 1]
        for k in range(16):
            kn = (k + 1) % 16
            mat = 1 if (k % 2 == 1) else 0
            bm.faces.new([r1[k], r1[kn], r2[kn], r2[k]]).material_index = mat

    # 3. Capital / Cornice (z=3.05..3.60)
    capital_tiers = [
        (3.05, 0.46),
        (3.20, 0.58),
        (3.40, 0.65),
        (3.55, 0.62),
    ]
    cap_rings = []
    for z, r in capital_tiers:
        ring = []
        for s in range(8):
            ang = s * (2.0 * math.pi / 8) + (math.pi / 8)
            # Weathered chipped break on one side corner
            chip = 0.72 if (s == 2 and z > 3.25) else 1.0
            vx = r * math.cos(ang) * chip
            vy = r * math.sin(ang) * chip
            vz = z - (0.12 if (s == 2 and z > 3.25) else 0.0)
            ring.append(bm.verts.new(Vector((vx, vy, vz))))
        cap_rings.append(ring)

    for l in range(len(cap_rings) - 1):
        r1 = cap_rings[l]
        r2 = cap_rings[l + 1]
        for s in range(8):
            sn = (s + 1) % 8
            bm.faces.new([r1[s], r1[sn], r2[sn], r2[s]]).material_index = 0

    bm.faces.new(cap_rings[-1]).material_index = 0

    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("RuinPillar", mesh)
    bpy.context.collection.objects.link(obj)

    obj.data.materials.append(get_or_create_material("mat_ancient_stone", (0.73, 0.56, 0.39), 0.85))
    obj.data.materials.append(get_or_create_material("mat_carved_groove", (0.53, 0.38, 0.25), 0.90))

    adjust_pivot_to_bottom(obj, center_xy=True)
    export_glb(obj, filepath)


# =============================================================================
# Main Driver
# =============================================================================

def main():
    kit_dir = os.path.dirname(os.path.abspath(__file__))
    print(f"Building desert v3 models into: {kit_dir}")

    build_palm_curved_asset(os.path.join(kit_dir, "palm_curved.glb"))
    build_palm_twin_asset(os.path.join(kit_dir, "palm_twin.glb"))
    build_cactus_saguaro_asset(os.path.join(kit_dir, "cactus_saguaro.glb"))
    build_cactus_cluster_asset(os.path.join(kit_dir, "cactus_cluster.glb"))
    build_cactus_prickly_asset(os.path.join(kit_dir, "cactus_prickly.glb"))
    build_agave_asset(os.path.join(kit_dir, "agave.glb"))
    build_dead_tree_asset(os.path.join(kit_dir, "dead_tree.glb"))
    build_desert_shrub_asset(os.path.join(kit_dir, "desert_shrub.glb"))
    build_sandstone_boulder_asset(os.path.join(kit_dir, "sandstone_boulder.glb"))
    build_sandstone_pillar_asset(os.path.join(kit_dir, "sandstone_pillar.glb"))
    build_sandstone_arch_asset(os.path.join(kit_dir, "sandstone_arch.glb"))
    build_ruin_pillar_asset(os.path.join(kit_dir, "ruin_pillar.glb"))

    print("ALL 12 DESERT V3 MODELS GENERATED SUCCESSFULLY!")


if __name__ == "__main__":
    main()
