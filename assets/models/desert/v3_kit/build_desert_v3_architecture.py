"""
Blender 5.2 Low-Poly Adobe Architecture, Temple & Stepped Pyramid Kit Generator
Generates 9 clean, faceted low-poly .glb assets into assets/models/desert/v3_kit/

Blender 5.2 API rules:
- No mesh.use_auto_smooth
- For flat shading: poly.use_smooth = False
- Principled BSDF: "Base Color", "Roughness", do not access "Specular"
- Pivot (0, 0, 0) at ground center (min_z = 0 in Blender -> min_y = 0 in Godot)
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


def get_or_create_material(name, base_color, roughness=0.85, metallic=0.0, emission_color=None, emission_strength=0.0):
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
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = metallic
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.25
        if emission_color and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (
                emission_color[0],
                emission_color[1],
                emission_color[2],
                1.0,
            )
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


class MaterialPalette:
    def __init__(self):
        self.materials = []
        self.name_to_index = {}

    def get_index(self, name, base_color, roughness=0.85, metallic=0.0, emission_color=None, emission_strength=0.0):
        if name in self.name_to_index:
            return self.name_to_index[name]
        mat = get_or_create_material(name, base_color, roughness, metallic, emission_color, emission_strength)
        idx = len(self.materials)
        self.materials.append(mat)
        self.name_to_index[name] = idx
        return idx

    def apply_to_object(self, obj):
        for mat in self.materials:
            obj.data.materials.append(mat)


def set_flat_shading(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = False


def ensure_ground_pivot(obj):
    bbox = [Vector(b) for b in obj.bound_box]
    min_z = min(b.z for b in bbox)
    if abs(min_z) > 1e-4:
        for v in obj.data.vertices:
            v.co.z -= min_z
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
# BMesh Primitives
# =============================================================================

def add_box(bm, center, size, mat_idx=0, top_scale=(1.0, 1.0)):
    cx, cy, cz = center
    sx, sy, sz = size
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    ts_x, ts_y = top_scale

    # 4 bottom verts (z - hz)
    v0 = bm.verts.new((cx - hx, cy - hy, cz - hz))
    v1 = bm.verts.new((cx + hx, cy - hy, cz - hz))
    v2 = bm.verts.new((cx + hx, cy + hy, cz - hz))
    v3 = bm.verts.new((cx - hx, cy + hy, cz - hz))

    # 4 top verts (z + hz)
    v4 = bm.verts.new((cx - hx * ts_x, cy - hy * ts_y, cz + hz))
    v5 = bm.verts.new((cx + hx * ts_x, cy - hy * ts_y, cz + hz))
    v6 = bm.verts.new((cx + hx * ts_x, cy + hy * ts_y, cz + hz))
    v7 = bm.verts.new((cx - hx * ts_x, cy + hy * ts_y, cz + hz))

    faces = [
        bm.faces.new([v3, v2, v1, v0]),  # Bottom
        bm.faces.new([v4, v5, v6, v7]),  # Top
        bm.faces.new([v0, v1, v5, v4]),  # South (-Y)
        bm.faces.new([v2, v3, v7, v6]),  # North (+Y)
        bm.faces.new([v3, v0, v4, v7]),  # West (-X)
        bm.faces.new([v1, v2, v6, v5]),  # East (+X)
    ]
    for f in faces:
        f.material_index = mat_idx
    return faces


def add_cylinder(bm, center, radius, height, segments=8, mat_idx=0, top_radius=None, axis='Z'):
    cx, cy, cz = center
    if top_radius is None:
        top_radius = radius
    half_h = height * 0.5

    bot_verts = []
    top_verts = []
    for s in range(segments):
        ang = 2.0 * math.pi * s / segments
        cos_a = math.cos(ang)
        sin_a = math.sin(ang)
        if axis == 'Z':
            bot_verts.append(bm.verts.new((cx + radius * cos_a, cy + radius * sin_a, cz - half_h)))
            top_verts.append(bm.verts.new((cx + top_radius * cos_a, cy + top_radius * sin_a, cz + half_h)))
        elif axis == 'Y':
            bot_verts.append(bm.verts.new((cx + radius * cos_a, cy - half_h, cz + radius * sin_a)))
            top_verts.append(bm.verts.new((cx + top_radius * cos_a, cy + half_h, cz + top_radius * sin_a)))
        elif axis == 'X':
            bot_verts.append(bm.verts.new((cx - half_h, cy + radius * cos_a, cz + radius * sin_a)))
            top_verts.append(bm.verts.new((cx + half_h, cy + top_radius * cos_a, cz + top_radius * sin_a)))

    faces = []
    # Bottom cap
    bot_cap = list(reversed(bot_verts))
    faces.append(bm.faces.new(bot_cap))
    # Top cap
    faces.append(bm.faces.new(top_verts))
    # Sides
    for s in range(segments):
        sn = (s + 1) % segments
        faces.append(bm.faces.new([bot_verts[s], bot_verts[sn], top_verts[sn], top_verts[s]]))

    for f in faces:
        f.material_index = mat_idx
    return faces


def add_wedge_x(bm, x_low, x_high, y_min, y_max, z_base, z_top, mat_idx=0, rise_towards_high=True):
    """
    Right triangular prism wedge along X.
    If rise_towards_high is True: slope starts at (x_low, z_base) and rises to (x_high, z_top).
    If False: slope starts at (x_high, z_base) and rises to (x_low, z_top).
    """
    v_b_ls = bm.verts.new((x_low, y_min, z_base))
    v_b_hs = bm.verts.new((x_high, y_min, z_base))
    v_b_hn = bm.verts.new((x_high, y_max, z_base))
    v_b_ln = bm.verts.new((x_low, y_max, z_base))

    faces = []
    # Bottom face
    faces.append(bm.faces.new([v_b_ln, v_b_hn, v_b_hs, v_b_ls]))

    if rise_towards_high:
        v_t_s = bm.verts.new((x_high, y_min, z_top))
        v_t_n = bm.verts.new((x_high, y_max, z_top))
        # Top sloped quad
        faces.append(bm.faces.new([v_b_ls, v_t_s, v_t_n, v_b_ln]))
        # High end vertical wall (+X)
        faces.append(bm.faces.new([v_b_hs, v_b_hn, v_t_n, v_t_s]))
        # South triangle (-Y)
        faces.append(bm.faces.new([v_b_ls, v_b_hs, v_t_s]))
        # North triangle (+Y)
        faces.append(bm.faces.new([v_b_hn, v_b_ln, v_t_n]))
    else:
        v_t_s = bm.verts.new((x_low, y_min, z_top))
        v_t_n = bm.verts.new((x_low, y_max, z_top))
        # Top sloped quad
        faces.append(bm.faces.new([v_b_hs, v_b_hn, v_t_n, v_t_s]))
        # Low end vertical wall (-X)
        faces.append(bm.faces.new([v_b_ln, v_b_ls, v_t_s, v_t_n]))
        # South triangle (-Y)
        faces.append(bm.faces.new([v_b_hs, v_b_ls, v_t_s]))
        # North triangle (+Y)
        faces.append(bm.faces.new([v_b_ls, v_b_hn, v_t_n]))

    for f in faces:
        f.material_index = mat_idx
    return faces


def add_wedge_y(bm, y_low, y_high, x_min, x_max, z_base, z_top, mat_idx=0, rise_towards_high=True):
    """
    Right triangular prism wedge along Y.
    If rise_towards_high is True: slope starts at (y_low, z_base) and rises to (y_high, z_top).
    If False: slope starts at (y_high, z_base) and rises to (y_low, z_top).
    """
    v_b_sw = bm.verts.new((x_min, y_low, z_base))
    v_b_se = bm.verts.new((x_max, y_low, z_base))
    v_b_ne = bm.verts.new((x_max, y_high, z_base))
    v_b_nw = bm.verts.new((x_min, y_high, z_base))

    faces = []
    # Bottom face
    faces.append(bm.faces.new([v_b_nw, v_b_ne, v_b_se, v_b_sw]))

    if rise_towards_high:
        v_t_e = bm.verts.new((x_max, y_high, z_top))
        v_t_w = bm.verts.new((x_min, y_high, z_top))
        # Top sloped quad
        faces.append(bm.faces.new([v_b_sw, v_b_se, v_t_e, v_t_w]))
        # High end vertical wall (+Y)
        faces.append(bm.faces.new([v_b_ne, v_b_nw, v_t_w, v_t_e]))
        # West triangle (-X)
        faces.append(bm.faces.new([v_b_nw, v_b_sw, v_t_w]))
        # East triangle (+X)
        faces.append(bm.faces.new([v_b_se, v_b_ne, v_t_e]))
    else:
        v_t_e = bm.verts.new((x_max, y_low, z_top))
        v_t_w = bm.verts.new((x_min, y_low, z_top))
        # Top sloped quad
        faces.append(bm.faces.new([v_b_nw, v_t_w, v_t_e, v_b_ne]))
        # Low end vertical wall (-Y)
        faces.append(bm.faces.new([v_b_sw, v_b_se, v_t_e, v_t_w]))
        # West triangle (-X)
        faces.append(bm.faces.new([v_b_sw, v_b_nw, v_t_w]))
        # East triangle (+X)
        faces.append(bm.faces.new([v_b_ne, v_b_se, v_t_e]))

    for f in faces:
        f.material_index = mat_idx
    return faces


# =============================================================================
# 1. adobe_house_1f.glb
# =============================================================================

def build_adobe_house_1f(filepath):
    clear_scene()
    palette = MaterialPalette()
    m_adobe = palette.get_index("mat_adobe", (0.87, 0.71, 0.48), roughness=0.88)
    m_adobe_dark = palette.get_index("mat_adobe_dark", (0.81, 0.63, 0.40), roughness=0.90)
    m_sand_trim = palette.get_index("mat_sandstone_trim", (0.85, 0.69, 0.43), roughness=0.82)
    m_sand_dark = palette.get_index("mat_sandstone_dark", (0.73, 0.55, 0.31), roughness=0.85)
    m_cedar = palette.get_index("mat_cedar_timber", (0.43, 0.29, 0.17), roughness=0.78)
    m_timber_lt = palette.get_index("mat_timber_light", (0.55, 0.37, 0.22), roughness=0.80)
    m_cloth_terra = palette.get_index("mat_cloth_terracotta", (0.72, 0.29, 0.20), roughness=0.92)
    m_cloth_turq = palette.get_index("mat_cloth_turquoise", (0.18, 0.55, 0.54), roughness=0.92)
    m_bronze = palette.get_index("mat_gilded_bronze", (0.83, 0.64, 0.23), roughness=0.45, metallic=0.75)
    m_clay = palette.get_index("mat_clay_pottery", (0.66, 0.35, 0.20), roughness=0.85)
    m_dark = palette.get_index("mat_dark_interior", (0.12, 0.09, 0.06), roughness=0.95)

    bm = bmesh.new()

    # Base sandstone plinth
    add_box(bm, (0.0, 0.0, 0.18), (6.35, 5.15, 0.36), mat_idx=m_sand_dark)

    # Main battered adobe walls
    add_box(bm, (0.0, 0.0, 1.70), (6.10, 4.90, 2.70), mat_idx=m_adobe, top_scale=(0.95, 0.95))

    # Rooftop flat deck
    add_box(bm, (0.0, 0.0, 3.00), (5.50, 4.30, 0.10), mat_idx=m_adobe_dark)

    # Roof parapets (outer rim)
    # North (+Y)
    add_box(bm, (0.0, 2.25, 3.25), (5.75, 0.30, 0.45), mat_idx=m_adobe)
    # South (-Y) left & right
    add_box(bm, (-1.75, -2.25, 3.25), (2.25, 0.30, 0.45), mat_idx=m_adobe)
    add_box(bm, (1.75, -2.25, 3.25), (2.25, 0.30, 0.45), mat_idx=m_adobe)
    # West (-X)
    add_box(bm, (-2.75, 0.0, 3.25), (0.30, 4.50, 0.45), mat_idx=m_adobe)
    # East (+X)
    add_box(bm, (2.75, 0.0, 3.25), (0.30, 4.50, 0.45), mat_idx=m_adobe)

    # 4 Corner decorative stone caps
    for cx in [-2.75, 2.75]:
        for cy in [-2.25, 2.25]:
            add_box(bm, (cx, cy, 3.52), (0.45, 0.45, 0.16), mat_idx=m_sand_trim)

    # Protruding cedar vigas along roofline (extending through Y)
    viga_xs = [-2.2, -1.3, -0.4, 0.5, 1.4, 2.3]
    for vx in viga_xs:
        add_cylinder(bm, (vx, 0.0, 2.92), radius=0.08, height=5.50, segments=6, mat_idx=m_cedar, axis='Y')

    # Recessed arched doorway facing -Y (Godot +Z)
    add_box(bm, (0.0, -2.42, 1.25), (1.40, 0.25, 2.30), mat_idx=m_sand_trim)
    add_box(bm, (0.0, -2.35, 1.20), (1.15, 0.10, 2.15), mat_idx=m_cedar)
    # Door iron handle
    add_box(bm, (0.35, -2.42, 1.15), (0.08, 0.06, 0.18), mat_idx=m_bronze)

    # Porch awning over doorway
    # 2 wooden diagonal brackets
    for bx in [-0.75, 0.75]:
        add_cylinder(bm, (bx, -2.85, 2.35), radius=0.05, height=0.90, segments=6, mat_idx=m_cedar, axis='Y')
    # Woven terracotta fabric canopy
    add_wedge_y(bm, -3.25, -2.45, -1.05, 1.05, 1.95, 2.50, mat_idx=m_cloth_terra, rise_towards_high=True)

    # 2 Recessed shuttered windows
    add_box(bm, (-1.80, -2.42, 1.70), (0.75, 0.15, 0.90), mat_idx=m_dark)
    add_box(bm, (-1.80, -2.44, 1.70), (0.65, 0.06, 0.80), mat_idx=m_cedar)
    add_box(bm, (2.85, 0.50, 1.70), (0.15, 0.75, 0.90), mat_idx=m_dark)
    add_box(bm, (2.87, 0.50, 1.70), (0.06, 0.65, 0.80), mat_idx=m_cedar)

    # Ground pottery amphorae & wooden crates
    add_cylinder(bm, (1.85, -2.05, 0.45), radius=0.22, height=0.65, segments=8, mat_idx=m_clay, top_radius=0.14)
    add_cylinder(bm, (2.15, -1.75, 0.38), radius=0.18, height=0.52, segments=8, mat_idx=m_clay, top_radius=0.10)
    add_box(bm, (-2.10, -2.00, 0.50), (0.65, 0.65, 0.65), mat_idx=m_timber_lt)
    add_box(bm, (-2.05, -2.00, 0.95), (0.50, 0.50, 0.45), mat_idx=m_timber_lt)

    mesh = bpy.data.meshes.new("AdobeHouse1F")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("AdobeHouse1F", mesh)
    bpy.context.collection.objects.link(obj)
    palette.apply_to_object(obj)
    ensure_ground_pivot(obj)
    export_glb(obj, filepath)


# =============================================================================
# 2. adobe_house_2f.glb
# =============================================================================

def build_adobe_house_2f(filepath):
    clear_scene()
    palette = MaterialPalette()
    m_adobe = palette.get_index("mat_adobe", (0.87, 0.71, 0.48), roughness=0.88)
    m_adobe_dark = palette.get_index("mat_adobe_dark", (0.81, 0.63, 0.40), roughness=0.90)
    m_sand_trim = palette.get_index("mat_sandstone_trim", (0.85, 0.69, 0.43), roughness=0.82)
    m_sand_dark = palette.get_index("mat_sandstone_dark", (0.73, 0.55, 0.31), roughness=0.85)
    m_cedar = palette.get_index("mat_cedar_timber", (0.43, 0.29, 0.17), roughness=0.78)
    m_timber_lt = palette.get_index("mat_timber_light", (0.55, 0.37, 0.22), roughness=0.80)
    m_cloth_terra = palette.get_index("mat_cloth_terracotta", (0.72, 0.29, 0.20), roughness=0.92)
    m_cloth_turq = palette.get_index("mat_cloth_turquoise", (0.18, 0.55, 0.54), roughness=0.92)
    m_bronze = palette.get_index("mat_gilded_bronze", (0.83, 0.64, 0.23), roughness=0.45, metallic=0.75)
    m_clay = palette.get_index("mat_clay_pottery", (0.66, 0.35, 0.20), roughness=0.85)
    m_dark = palette.get_index("mat_dark_interior", (0.12, 0.09, 0.06), roughness=0.95)

    bm = bmesh.new()

    # Ground floor plinth & walls
    add_box(bm, (0.0, 0.0, 0.18), (7.15, 5.95, 0.36), mat_idx=m_sand_dark)
    add_box(bm, (0.0, 0.0, 1.70), (6.90, 5.70, 2.70), mat_idx=m_adobe, top_scale=(0.96, 0.96))
    # 1F ceiling / terrace floor
    add_box(bm, (0.0, 0.0, 3.15), (7.05, 5.85, 0.20), mat_idx=m_sand_trim)

    # 2F walls (offset toward rear +Y)
    add_box(bm, (-0.30, 0.75, 4.65), (5.10, 4.10, 2.80), mat_idx=m_adobe, top_scale=(0.94, 0.94))
    # 2F roof deck & parapet
    add_box(bm, (-0.30, 0.75, 6.10), (5.00, 4.00, 0.15), mat_idx=m_adobe_dark)
    add_box(bm, (-0.30, 2.70, 6.35), (5.00, 0.25, 0.40), mat_idx=m_adobe)
    add_box(bm, (-2.75, 0.75, 6.35), (0.25, 4.00, 0.40), mat_idx=m_adobe)
    add_box(bm, (2.15, 0.75, 6.35), (0.25, 4.00, 0.40), mat_idx=m_adobe)

    # Vigas on 1F roofline and 2F roofline
    for vx in [-2.4, -1.4, -0.4, 0.6, 1.6, 2.6]:
        add_cylinder(bm, (vx, 0.0, 3.05), radius=0.08, height=6.20, segments=6, mat_idx=m_cedar, axis='Y')
    for vx in [-2.0, -1.1, -0.2, 0.7, 1.6]:
        add_cylinder(bm, (vx, 0.75, 5.95), radius=0.07, height=4.50, segments=6, mat_idx=m_cedar, axis='Y')

    # Front terrace railing (timber posts and rails at y = -2.65, z = 3.2..4.1)
    for rx in [-3.2, -1.8, -0.4, 1.0, 2.4]:
        add_cylinder(bm, (rx, -2.65, 3.70), radius=0.06, height=0.90, segments=6, mat_idx=m_cedar)
    add_box(bm, (-0.40, -2.65, 4.12), (5.80, 0.12, 0.08), mat_idx=m_cedar)

    # Exterior stone steps on East side (+X: x = 2.8..3.5, y = -1.8..1.2)
    step_count = 8
    step_dz = 3.15 / step_count
    step_dy = 2.80 / step_count
    for i in range(step_count):
        sz = 0.5 * step_dz * (i + 1)
        add_box(bm, (3.15, -1.60 + (i + 0.5) * step_dy, sz), (0.65, step_dy * 1.05, step_dz * (i + 1)), mat_idx=m_sand_trim)

    # Ground entrance door & dual-striped awning on front (-Y)
    add_box(bm, (-0.80, -2.82, 1.25), (1.40, 0.25, 2.30), mat_idx=m_sand_trim)
    add_box(bm, (-0.80, -2.75, 1.20), (1.15, 0.10, 2.15), mat_idx=m_cedar)

    # Alternating terracotta / turquoise awning stripes
    awning_segments = 6
    aw_w = 2.60 / awning_segments
    for i in range(awning_segments):
        x_min = -2.10 + i * aw_w
        x_max = x_min + aw_w
        mat = m_cloth_terra if (i % 2 == 0) else m_cloth_turq
        add_wedge_y(bm, -3.65, -2.82, x_min, x_max, 2.05, 2.55, mat_idx=mat, rise_towards_high=True)

    # 2F Arched terrace entrance door
    add_box(bm, (-0.30, -1.25, 4.45), (1.20, 0.20, 2.10), mat_idx=m_sand_trim)
    add_box(bm, (-0.30, -1.20, 4.40), (1.00, 0.08, 1.95), mat_idx=m_cedar)

    # Recessed windows
    add_box(bm, (-2.20, -2.82, 1.70), (0.75, 0.15, 0.90), mat_idx=m_dark)
    add_box(bm, (-2.20, -2.84, 1.70), (0.65, 0.06, 0.80), mat_idx=m_cedar)
    add_box(bm, (-1.80, -1.25, 4.80), (0.70, 0.15, 0.85), mat_idx=m_dark)
    add_box(bm, (-1.80, -1.27, 4.80), (0.60, 0.06, 0.75), mat_idx=m_cedar)

    # Hanging bronze lantern on bracket
    add_cylinder(bm, (0.25, -2.95, 2.50), radius=0.03, height=0.45, segments=6, mat_idx=m_bronze, axis='Y')
    add_cylinder(bm, (0.25, -3.15, 2.25), radius=0.12, height=0.28, segments=6, mat_idx=m_bronze)

    mesh = bpy.data.meshes.new("AdobeHouse2F")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("AdobeHouse2F", mesh)
    bpy.context.collection.objects.link(obj)
    palette.apply_to_object(obj)
    ensure_ground_pivot(obj)
    export_glb(obj, filepath)


# =============================================================================
# 3. adobe_bazaar_shop.glb
# =============================================================================

def build_adobe_bazaar_shop(filepath):
    clear_scene()
    palette = MaterialPalette()
    m_adobe = palette.get_index("mat_adobe", (0.87, 0.71, 0.48), roughness=0.88)
    m_adobe_dark = palette.get_index("mat_adobe_dark", (0.81, 0.63, 0.40), roughness=0.90)
    m_sand_trim = palette.get_index("mat_sandstone_trim", (0.85, 0.69, 0.43), roughness=0.82)
    m_sand_dark = palette.get_index("mat_sandstone_dark", (0.73, 0.55, 0.31), roughness=0.85)
    m_cedar = palette.get_index("mat_cedar_timber", (0.43, 0.29, 0.17), roughness=0.78)
    m_timber_lt = palette.get_index("mat_timber_light", (0.55, 0.37, 0.22), roughness=0.80)
    m_cloth_terra = palette.get_index("mat_cloth_terracotta", (0.72, 0.29, 0.20), roughness=0.92)
    m_cloth_turq = palette.get_index("mat_cloth_turquoise", (0.18, 0.55, 0.54), roughness=0.92)
    m_bronze = palette.get_index("mat_gilded_bronze", (0.83, 0.64, 0.23), roughness=0.45, metallic=0.75)
    m_clay = palette.get_index("mat_clay_pottery", (0.66, 0.35, 0.20), roughness=0.85)

    bm = bmesh.new()

    # Sandstone plinth
    add_box(bm, (0.0, 0.0, 0.16), (7.35, 4.75, 0.32), mat_idx=m_sand_dark)

    # Adobe back and side walls (front -Y completely open!)
    add_box(bm, (0.0, 2.05, 1.80), (7.20, 0.45, 3.00), mat_idx=m_adobe)
    add_box(bm, (-3.35, 0.25, 1.80), (0.45, 3.80, 3.00), mat_idx=m_adobe)
    add_box(bm, (3.35, 0.25, 1.80), (0.45, 3.80, 3.00), mat_idx=m_adobe)
    # Roof flat slab
    add_box(bm, (0.0, 0.60, 3.35), (7.20, 3.30, 0.18), mat_idx=m_adobe_dark)

    # Timber pergola frame: 4 posts and crossbeams
    post_coords = [(-3.2, -2.0), (3.2, -2.0), (-1.2, -2.0), (1.2, -2.0)]
    for px, py in post_coords:
        add_cylinder(bm, (px, py, 1.70), radius=0.10, height=3.00, segments=6, mat_idx=m_cedar)
    # Header beam across front
    add_box(bm, (0.0, -2.0, 3.22), (7.00, 0.22, 0.20), mat_idx=m_cedar)
    # Side beams connecting to adobe back wall
    add_box(bm, (-3.2, 0.0, 3.22), (0.20, 4.00, 0.20), mat_idx=m_cedar)
    add_box(bm, (3.2, 0.0, 3.22), (0.20, 4.00, 0.20), mat_idx=m_cedar)

    # Striped awning projecting forward (-Y) from pergola
    stripes = 8
    str_w = 6.80 / stripes
    for i in range(stripes):
        x_min = -3.40 + i * str_w
        x_max = x_min + str_w
        mat = m_cloth_terra if (i % 2 == 0) else m_cloth_turq
        add_wedge_y(bm, -2.65, -1.85, x_min, x_max, 2.30, 3.28, mat_idx=mat, rise_towards_high=True)

    # Front display counter
    add_box(bm, (0.0, -0.75, 0.80), (4.60, 0.90, 0.95), mat_idx=m_sand_trim)
    add_box(bm, (0.0, -0.75, 1.30), (4.40, 0.80, 0.10), mat_idx=m_timber_lt)

    # Bazaar wares: spice mounds (saffron, curry, paprika)
    m_saffron = palette.get_index("mat_saffron", (0.85, 0.35, 0.12), roughness=0.95)
    m_curry = palette.get_index("mat_curry", (0.88, 0.68, 0.18), roughness=0.95)
    m_cumin = palette.get_index("mat_cumin", (0.55, 0.40, 0.22), roughness=0.95)

    add_cylinder(bm, (-1.2, -0.75, 1.48), radius=0.28, height=0.25, segments=8, mat_idx=m_saffron, top_radius=0.08)
    add_cylinder(bm, (-0.4, -0.75, 1.48), radius=0.28, height=0.25, segments=8, mat_idx=m_curry, top_radius=0.08)
    add_cylinder(bm, (0.4, -0.75, 1.48), radius=0.28, height=0.25, segments=8, mat_idx=m_cumin, top_radius=0.08)

    # Clay amphorae & rolled rugs on display
    add_cylinder(bm, (1.3, -0.75, 1.62), radius=0.18, height=0.55, segments=8, mat_idx=m_clay, top_radius=0.10)
    add_cylinder(bm, (1.7, -0.75, 1.58), radius=0.16, height=0.48, segments=8, mat_idx=m_clay, top_radius=0.09)

    # Hanging woven carpets on rear wall
    add_box(bm, (-1.8, 1.78, 2.00), (1.40, 0.06, 1.80), mat_idx=m_cloth_terra)
    add_box(bm, (1.8, 1.78, 2.00), (1.40, 0.06, 1.80), mat_idx=m_cloth_turq)

    mesh = bpy.data.meshes.new("AdobeBazaarShop")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("AdobeBazaarShop", mesh)
    bpy.context.collection.objects.link(obj)
    palette.apply_to_object(obj)
    ensure_ground_pivot(obj)
    export_glb(obj, filepath)


# =============================================================================
# 4. adobe_gate_tower.glb
# =============================================================================

def build_adobe_gate_tower(filepath):
    clear_scene()
    palette = MaterialPalette()
    m_adobe = palette.get_index("mat_adobe", (0.87, 0.71, 0.48), roughness=0.88)
    m_adobe_dark = palette.get_index("mat_adobe_dark", (0.81, 0.63, 0.40), roughness=0.90)
    m_sand_trim = palette.get_index("mat_sandstone_trim", (0.85, 0.69, 0.43), roughness=0.82)
    m_sand_dark = palette.get_index("mat_sandstone_dark", (0.73, 0.55, 0.31), roughness=0.85)
    m_cedar = palette.get_index("mat_cedar_timber", (0.43, 0.29, 0.17), roughness=0.78)
    m_bronze = palette.get_index("mat_gilded_bronze", (0.83, 0.64, 0.23), roughness=0.45, metallic=0.75)

    bm = bmesh.new()

    # Twin bastion towers: Left (x = -3.8..-1.7), Right (x = 1.7..3.8)
    # Clear opening between towers is x = -1.7..+1.7 (3.4m wide), height y = 0..3.45m!
    # Left bastion tower: center x = -2.75, width 2.10, depth 3.40
    add_box(bm, (-2.75, 0.0, 0.20), (2.25, 3.55, 0.40), mat_idx=m_sand_dark)
    add_box(bm, (-2.75, 0.0, 2.85), (2.10, 3.40, 4.90), mat_idx=m_adobe, top_scale=(0.93, 0.93))

    # Right bastion tower: center x = 2.75, width 2.10, depth 3.40
    add_box(bm, (2.75, 0.0, 0.20), (2.25, 3.55, 0.40), mat_idx=m_sand_dark)
    add_box(bm, (2.75, 0.0, 2.85), (2.10, 3.40, 4.90), mat_idx=m_adobe, top_scale=(0.93, 0.93))

    # Arch bridge connecting the towers from z = 3.50m to z = 5.30m
    add_box(bm, (0.0, 0.0, 4.40), (3.40, 3.40, 1.80), mat_idx=m_adobe)
    # Corbeled springers under arch
    add_box(bm, (-1.55, 0.0, 3.50), (0.35, 3.40, 0.30), mat_idx=m_sand_trim)
    add_box(bm, (1.55, 0.0, 3.50), (0.35, 3.40, 0.30), mat_idx=m_sand_trim)

    # Deck floor across bridge & towers at z = 5.25m
    add_box(bm, (0.0, 0.0, 5.25), (7.40, 3.30, 0.15), mat_idx=m_sand_trim)

    # Crenelated parapets:
    # Front parapet (y = -1.60, z = 5.30..5.95)
    for px in [-3.5, -2.6, -1.7, 0.0, 1.7, 2.6, 3.5]:
        add_box(bm, (px, -1.60, 5.75), (0.55, 0.25, 0.65), mat_idx=m_adobe)
    # Back parapet (y = 1.60)
    for px in [-3.5, -2.6, -1.7, 0.0, 1.7, 2.6, 3.5]:
        add_box(bm, (px, 1.60, 5.75), (0.55, 0.25, 0.65), mat_idx=m_adobe)
    # Outer side parapets
    add_box(bm, (-3.70, 0.0, 5.75), (0.25, 3.20, 0.65), mat_idx=m_adobe)
    add_box(bm, (3.70, 0.0, 5.75), (0.25, 3.20, 0.65), mat_idx=m_adobe)

    # Protruding roof vigas under bridge and tower parapets
    for vx in [-1.0, 0.0, 1.0]:
        add_cylinder(bm, (vx, 0.0, 5.05), radius=0.08, height=3.80, segments=6, mat_idx=m_cedar, axis='Y')
    for vx in [-3.2, -2.3, 2.3, 3.2]:
        add_cylinder(bm, (vx, 0.0, 5.05), radius=0.08, height=3.80, segments=6, mat_idx=m_cedar, axis='Y')

    # Gilded bronze torch sconces flanking the portal
    add_cylinder(bm, (-1.85, -1.75, 2.80), radius=0.04, height=0.40, segments=6, mat_idx=m_bronze, axis='Y')
    add_cylinder(bm, (-1.85, -1.95, 2.85), radius=0.14, height=0.22, segments=6, mat_idx=m_bronze)
    add_cylinder(bm, (1.85, -1.75, 2.80), radius=0.04, height=0.40, segments=6, mat_idx=m_bronze, axis='Y')
    add_cylinder(bm, (1.85, -1.95, 2.85), radius=0.14, height=0.22, segments=6, mat_idx=m_bronze)

    mesh = bpy.data.meshes.new("AdobeGateTower")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("AdobeGateTower", mesh)
    bpy.context.collection.objects.link(obj)
    palette.apply_to_object(obj)
    ensure_ground_pivot(obj)
    export_glb(obj, filepath)


# =============================================================================
# 5. desert_dry_well.glb
# =============================================================================

def build_desert_dry_well(filepath):
    clear_scene()
    palette = MaterialPalette()
    m_sand_trim = palette.get_index("mat_sandstone_trim", (0.85, 0.69, 0.43), roughness=0.82)
    m_sand_dark = palette.get_index("mat_sandstone_dark", (0.73, 0.55, 0.31), roughness=0.85)
    m_cedar = palette.get_index("mat_cedar_timber", (0.43, 0.29, 0.17), roughness=0.78)
    m_timber_lt = palette.get_index("mat_timber_light", (0.55, 0.37, 0.22), roughness=0.80)
    m_rope = palette.get_index("mat_rope", (0.68, 0.54, 0.34), roughness=0.92)
    m_bronze = palette.get_index("mat_gilded_bronze", (0.83, 0.64, 0.23), roughness=0.45, metallic=0.75)
    m_dark = palette.get_index("mat_dark_interior", (0.12, 0.09, 0.06), roughness=0.95)

    bm = bmesh.new()

    # Octagonal sandstone foundation plinth (r = 1.65, h = 0.22)
    add_cylinder(bm, (0.0, 0.0, 0.11), radius=1.65, height=0.22, segments=8, mat_idx=m_sand_dark)

    # Octagonal outer well curb (r = 1.45, h = 0.95 from z = 0.22 to z = 1.17)
    add_cylinder(bm, (0.0, 0.0, 0.69), radius=1.45, height=0.95, segments=8, mat_idx=m_sand_trim)
    # Inner dark well pit
    add_cylinder(bm, (0.0, 0.0, 0.72), radius=1.05, height=0.96, segments=8, mat_idx=m_dark)

    # Two vertical timber posts at x = -1.20 and x = 1.20
    add_cylinder(bm, (-1.20, 0.0, 1.95), radius=0.11, height=2.30, segments=6, mat_idx=m_cedar)
    add_cylinder(bm, (1.20, 0.0, 1.95), radius=0.11, height=2.30, segments=6, mat_idx=m_cedar)
    # Top crossbeam
    add_box(bm, (0.0, 0.0, 3.05), (2.65, 0.20, 0.18), mat_idx=m_cedar)

    # Windlass roller drum (horizontal cylinder along X at z = 2.05)
    add_cylinder(bm, (0.0, 0.0, 2.05), radius=0.11, height=2.15, segments=8, mat_idx=m_timber_lt, axis='X')
    # Coiled rope on roller
    add_cylinder(bm, (-0.15, 0.0, 2.05), radius=0.14, height=0.60, segments=8, mat_idx=m_rope, axis='X')
    # Hanging rope descending down
    add_cylinder(bm, (-0.15, 0.12, 1.40), radius=0.03, height=1.30, segments=6, mat_idx=m_rope)
    # Crank handle on East post
    add_cylinder(bm, (1.35, 0.0, 2.05), radius=0.03, height=0.30, segments=6, mat_idx=m_bronze, axis='X')
    add_cylinder(bm, (1.48, 0.15, 2.05), radius=0.03, height=0.32, segments=6, mat_idx=m_bronze, axis='Y')

    # Peaked shingled timber canopy roof (z = 3.05..3.85, span X = 2.70, depth Y = 2.10)
    # South roof slope
    add_wedge_y(bm, -1.05, 0.0, -1.35, 1.35, 3.05, 3.85, mat_idx=m_sand_dark, rise_towards_high=True)
    # North roof slope
    add_wedge_y(bm, 0.0, 1.05, -1.35, 1.35, 3.05, 3.85, mat_idx=m_sand_dark, rise_towards_high=False)
    # Ridge cap
    add_box(bm, (0.0, 0.0, 3.86), (2.75, 0.16, 0.10), mat_idx=m_cedar)

    # Wooden bucket resting on the curb
    add_cylinder(bm, (0.65, 0.85, 1.35), radius=0.22, height=0.38, segments=8, mat_idx=m_timber_lt, top_radius=0.17)

    mesh = bpy.data.meshes.new("DesertDryWell")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("DesertDryWell", mesh)
    bpy.context.collection.objects.link(obj)
    palette.apply_to_object(obj)
    ensure_ground_pivot(obj)
    export_glb(obj, filepath)


# =============================================================================
# 6. ancient_watchtower.glb
# =============================================================================

def build_ancient_watchtower(filepath):
    clear_scene()
    palette = MaterialPalette()
    m_sand_trim = palette.get_index("mat_sandstone_trim", (0.85, 0.69, 0.43), roughness=0.82)
    m_sand_dark = palette.get_index("mat_sandstone_dark", (0.73, 0.55, 0.31), roughness=0.85)
    m_bronze = palette.get_index("mat_gilded_bronze", (0.83, 0.64, 0.23), roughness=0.45, metallic=0.75)
    m_ember = palette.get_index("mat_ember", (0.85, 0.32, 0.12), roughness=0.90, emission_color=(0.85, 0.32, 0.12), emission_strength=1.5)
    m_dark = palette.get_index("mat_dark_interior", (0.12, 0.09, 0.06), roughness=0.95)

    bm = bmesh.new()

    # Stepped sandstone plinth (z = 0.0..0.85)
    add_box(bm, (0.0, 0.0, 0.22), (6.20, 6.20, 0.45), mat_idx=m_sand_dark)
    add_box(bm, (0.0, 0.0, 0.65), (5.75, 5.75, 0.42), mat_idx=m_sand_trim)

    # 4 Corner battered buttresses at base
    for bx, by in [(-2.7, -2.7), (2.7, -2.7), (-2.7, 2.7), (2.7, 2.7)]:
        add_box(bm, (bx, by, 1.85), (0.95, 0.95, 2.40), mat_idx=m_sand_dark, top_scale=(0.50, 0.50))

    # Tapered tower shaft (z = 0.85..8.10, base 5.2m -> top 4.4m)
    add_box(bm, (0.0, 0.0, 4.48), (5.20, 5.20, 7.25), mat_idx=m_sand_trim, top_scale=(0.846, 0.846))

    # Recessed arrow slits on all 4 faces
    for z_pos in [3.60, 6.00]:
        add_box(bm, (0.0, -2.48, z_pos), (0.28, 0.15, 0.95), mat_idx=m_dark)
        add_box(bm, (0.0, 2.48, z_pos), (0.28, 0.15, 0.95), mat_idx=m_dark)
        add_box(bm, (-2.48, 0.0, z_pos), (0.15, 0.28, 0.95), mat_idx=m_dark)
        add_box(bm, (2.48, 0.0, z_pos), (0.15, 0.28, 0.95), mat_idx=m_dark)

    # Overhanging corbeled cornice (z = 8.10..8.65, flares from 4.4m to 5.4m)
    add_box(bm, (0.0, 0.0, 8.22), (4.70, 4.70, 0.25), mat_idx=m_sand_dark)
    add_box(bm, (0.0, 0.0, 8.47), (5.10, 5.10, 0.25), mat_idx=m_sand_trim)
    add_box(bm, (0.0, 0.0, 8.65), (5.40, 5.40, 0.15), mat_idx=m_sand_dark)

    # Battlement deck at z = 8.65
    add_box(bm, (0.0, 0.0, 8.70), (5.10, 5.10, 0.10), mat_idx=m_sand_trim)

    # Crenelated parapet wall (z = 8.70..9.40)
    for px in [-2.4, -0.8, 0.8, 2.4]:
        add_box(bm, (px, -2.55, 9.10), (0.70, 0.25, 0.65), mat_idx=m_sand_trim)
        add_box(bm, (px, 2.55, 9.10), (0.70, 0.25, 0.65), mat_idx=m_sand_trim)
    for py in [-1.6, 0.0, 1.6]:
        add_box(bm, (-2.55, py, 9.10), (0.25, 0.70, 0.65), mat_idx=m_sand_trim)
        add_box(bm, (2.55, py, 9.10), (0.25, 0.70, 0.65), mat_idx=m_sand_trim)

    # Summit signal brazier bowl on pedestal (z = 8.70..10.00)
    # Octagonal stone pedestal
    add_cylinder(bm, (0.0, 0.0, 8.95), radius=0.55, height=0.50, segments=8, mat_idx=m_sand_dark)
    # Gilded bronze bowl
    add_cylinder(bm, (0.0, 0.0, 9.45), radius=0.80, height=0.50, segments=8, mat_idx=m_bronze, top_radius=0.55)
    # Charcoal & glowing ember cone
    add_cylinder(bm, (0.0, 0.0, 9.80), radius=0.60, height=0.40, segments=8, mat_idx=m_ember, top_radius=0.10)

    mesh = bpy.data.meshes.new("AncientWatchtower")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("AncientWatchtower", mesh)
    bpy.context.collection.objects.link(obj)
    palette.apply_to_object(obj)
    ensure_ground_pivot(obj)
    export_glb(obj, filepath)


# =============================================================================
# 7. sandstone_temple.glb
# =============================================================================

def build_sandstone_temple(filepath):
    clear_scene()
    palette = MaterialPalette()
    m_sand_trim = palette.get_index("mat_sandstone_trim", (0.85, 0.69, 0.43), roughness=0.82)
    m_sand_dark = palette.get_index("mat_sandstone_dark", (0.73, 0.55, 0.31), roughness=0.85)
    m_purple = palette.get_index("mat_purple_obsidian", (0.29, 0.21, 0.36), roughness=0.60)
    m_bronze = palette.get_index("mat_gilded_bronze", (0.83, 0.64, 0.23), roughness=0.45, metallic=0.75)
    m_dark = palette.get_index("mat_dark_interior", (0.12, 0.09, 0.06), roughness=0.95)

    bm = bmesh.new()

    # Stepped 2-tier plinth (12.2m x 10.2m x 0.9m)
    add_box(bm, (0.0, 0.0, 0.22), (12.20, 10.20, 0.45), mat_idx=m_sand_dark)
    add_box(bm, (0.0, 0.0, 0.67), (11.60, 9.60, 0.45), mat_idx=m_sand_trim)

    # Front entrance stairs on -Y (Godot +Z) stepping down to z = 0
    step_count = 4
    for i in range(step_count):
        sz = (step_count - i) * 0.22
        add_box(bm, (0.0, -5.10 - (i + 0.5) * 0.45, sz * 0.5), (5.20, 0.48, sz), mat_idx=m_sand_dark)

    # 4 Fluted columns at (±4.4, ±3.4) matching existing pillar collider coordinates!
    col_coords = [(-4.4, -3.4), (4.4, -3.4), (-4.4, 3.4), (4.4, 3.4)]
    for cx, cy in col_coords:
        # Square plinth base
        add_box(bm, (cx, cy, 1.10), (1.50, 1.50, 0.40), mat_idx=m_sand_dark)
        # 8-sided fluted column shaft (radius 0.65m, height 4.60m from z = 1.30 to 5.90)
        add_cylinder(bm, (cx, cy, 3.60), radius=0.65, height=4.60, segments=8, mat_idx=m_sand_trim)
        # Carved capital
        add_cylinder(bm, (cx, cy, 6.05), radius=0.85, height=0.35, segments=8, mat_idx=m_sand_dark, top_radius=0.95)

    # Entablature & carved monumental frieze spanning columns (z = 6.20..6.90)
    add_box(bm, (0.0, 0.0, 6.55), (11.40, 9.40, 0.70), mat_idx=m_sand_trim)
    add_box(bm, (0.0, -4.75, 6.55), (11.00, 0.15, 0.50), mat_idx=m_sand_dark)

    # Stepped Gable Pediment with winged sun motif over front columns (y = -3.4, z = 6.90..7.80)
    # Triangular gable pediment on front
    add_box(bm, (0.0, -3.40, 7.15), (9.80, 2.20, 0.50), mat_idx=m_sand_dark, top_scale=(0.75, 1.0))
    add_box(bm, (0.0, -3.40, 7.55), (6.80, 2.00, 0.45), mat_idx=m_sand_trim, top_scale=(0.50, 1.0))
    # Winged sun medallion carved in front face
    add_cylinder(bm, (0.0, -4.55, 7.30), radius=0.65, height=0.15, segments=8, mat_idx=m_bronze, axis='Y')
    add_box(bm, (-1.00, -4.52, 7.30), (0.85, 0.10, 0.28), mat_idx=m_bronze)
    add_box(bm, (1.00, -4.52, 7.30), (0.85, 0.10, 0.28), mat_idx=m_bronze)

    # Sanctuary backdrop wall on rear +Y (Godot -Z)
    add_box(bm, (0.0, 3.20, 3.55), (9.20, 1.60, 5.30), mat_idx=m_sand_trim)
    # Recessed ceremonial altar niche
    add_box(bm, (0.0, 2.45, 2.80), (2.50, 0.40, 3.80), mat_idx=m_dark)
    add_box(bm, (0.0, 2.50, 2.80), (2.20, 0.10, 3.50), mat_idx=m_purple)
    # Gilded altar table inside niche
    add_box(bm, (0.0, 2.65, 1.45), (1.60, 0.70, 0.90), mat_idx=m_bronze)

    mesh = bpy.data.meshes.new("SandstoneTemple")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SandstoneTemple", mesh)
    bpy.context.collection.objects.link(obj)
    palette.apply_to_object(obj)
    ensure_ground_pivot(obj)
    export_glb(obj, filepath)


# =============================================================================
# 8. purple_ancient_gate.glb
# =============================================================================

def build_purple_ancient_gate(filepath):
    clear_scene()
    palette = MaterialPalette()
    m_purple = palette.get_index("mat_purple_obsidian", (0.29, 0.21, 0.36), roughness=0.60)
    m_rune = palette.get_index("mat_purple_rune", (0.55, 0.37, 0.84), roughness=0.35, emission_color=(0.55, 0.37, 0.84), emission_strength=2.5)
    m_sand_trim = palette.get_index("mat_sandstone_trim", (0.85, 0.69, 0.43), roughness=0.82)
    m_sand_dark = palette.get_index("mat_sandstone_dark", (0.73, 0.55, 0.31), roughness=0.85)
    m_bronze = palette.get_index("mat_gilded_bronze", (0.83, 0.64, 0.23), roughness=0.45, metallic=0.75)

    bm = bmesh.new()

    # Twin stepped monumental piers centered at x = -2.2 and x = +2.2
    # Clear opening between piers: x = -1.55..+1.55 (3.1m wide), height up to 4.3m completely clear!
    for px in [-2.2, 2.2]:
        # Stepped plinth base (z = 0..0.50)
        add_box(bm, (px, 0.0, 0.25), (1.50, 1.80, 0.50), mat_idx=m_purple)
        # Main pier shaft (z = 0.50..4.90)
        add_box(bm, (px, 0.0, 2.70), (1.30, 1.50, 4.40), mat_idx=m_purple)
        # Sandstone trim bands on pier
        add_box(bm, (px, 0.0, 1.60), (1.35, 1.55, 0.25), mat_idx=m_sand_trim)
        add_box(bm, (px, 0.0, 3.40), (1.35, 1.55, 0.25), mat_idx=m_sand_trim)
        # Inlaid glowing violet rune crystal channels on front and outer faces
        add_box(bm, (px, -0.77, 2.70), (0.22, 0.06, 3.20), mat_idx=m_rune)
        outer_x = (px - 0.66) if px < 0 else (px + 0.66)
        add_box(bm, (outer_x, 0.0, 2.70), (0.06, 0.22, 3.20), mat_idx=m_rune)
        # Capital cornice at top of pier (z = 4.90..5.40)
        add_box(bm, (px, 0.0, 5.15), (1.50, 1.70, 0.50), mat_idx=m_purple)

    # Overhanging carved lintel beam spanning between the piers (z = 4.30..5.50, x = -3.5..3.5)
    add_box(bm, (0.0, 0.0, 4.90), (7.00, 1.60, 1.20), mat_idx=m_purple)
    # Underside corbeled arch trims
    add_box(bm, (-1.80, 0.0, 4.40), (0.50, 1.62, 0.30), mat_idx=m_sand_trim)
    add_box(bm, (1.80, 0.0, 4.40), (0.50, 1.62, 0.30), mat_idx=m_sand_trim)
    # Lintel cornice cap
    add_box(bm, (0.0, 0.0, 5.55), (7.40, 1.70, 0.18), mat_idx=m_sand_dark)

    # Twin horn-shaped obelisk finials on top of lintel (x = ±2.2, z = 5.60..6.20)
    for px in [-2.2, 2.2]:
        add_box(bm, (px, 0.0, 5.90), (0.60, 0.60, 0.60), mat_idx=m_purple, top_scale=(0.30, 0.30))
        add_cylinder(bm, (px, 0.0, 6.15), radius=0.08, height=0.20, segments=6, mat_idx=m_rune)

    mesh = bpy.data.meshes.new("PurpleAncientGate")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("PurpleAncientGate", mesh)
    bpy.context.collection.objects.link(obj)
    palette.apply_to_object(obj)
    ensure_ground_pivot(obj)
    export_glb(obj, filepath)


# =============================================================================
# 9. pyramid_stepped_shell.glb (Monumental 3x Smooth-Sloped Giza Pyramid + West Pylon Portal)
# =============================================================================

def _add_quad_outward(bm, p0, p1, p2, p3, mat_idx):
    v0 = bm.verts.new(p0)
    v1 = bm.verts.new(p1)
    v2 = bm.verts.new(p2)
    v3 = bm.verts.new(p3)
    f = bm.faces.new([v0, v1, v2, v3])
    f.material_index = mat_idx
    return f


def _add_tri_outward(bm, p0, p1, p2, mat_idx):
    v0 = bm.verts.new(p0)
    v1 = bm.verts.new(p1)
    v2 = bm.verts.new(p2)
    f = bm.faces.new([v0, v1, v2])
    f.material_index = mat_idx
    return f


def _add_sloped_pyramid_band(bm, z0, z1, h0, h1, mat_idx, west_door_half_y=None):
    """Dựng khối chóp cụt 4 mặt dốc trơn. Nếu có west_door_half_y thì mặt Tây chia 2 cánh chừa cửa hầm."""
    # Đỉnh đáy (CCW nhìn từ trên: SW -> SE -> NE -> NW)
    b_sw = (-h0, -h0, z0)
    b_se = (h0, -h0, z0)
    b_ne = (h0, h0, z0)
    b_nw = (-h0, h0, z0)
    t_sw = (-h1, -h1, z1)
    t_se = (h1, -h1, z1)
    t_ne = (h1, h1, z1)
    t_nw = (-h1, h1, z1)

    # Mặt Nam (-Y), Đông (+X), Bắc (+Y)
    _add_quad_outward(bm, b_sw, b_se, t_se, t_sw, mat_idx)
    _add_quad_outward(bm, b_se, b_ne, t_ne, t_se, mat_idx)
    _add_quad_outward(bm, b_ne, b_nw, t_nw, t_ne, mat_idx)

    # Mặt Tây (-X)
    if west_door_half_y is None or west_door_half_y <= 0.0:
        _add_quad_outward(bm, b_nw, b_sw, t_sw, t_nw, mat_idx)
    else:
        dy = west_door_half_y
        # Tính x tương ứng trên mặt dốc Tây tại đáy & đỉnh để đồng phẳng 100%
        _add_quad_outward(bm, b_nw, (-h0, dy, z0), (-h1, dy, z1), t_nw, mat_idx)
        _add_quad_outward(bm, (-h0, -dy, z0), b_sw, t_sw, (-h1, -dy, z1), mat_idx)


def build_pyramid_stepped_shell(filepath):
    clear_scene()
    palette = MaterialPalette()
    m_body = palette.get_index("mat_sandstone_body", (0.87, 0.72, 0.49), roughness=0.88)
    m_adobe_dark = palette.get_index("mat_adobe_dark", (0.80, 0.62, 0.39), roughness=0.90)
    m_sand_trim = palette.get_index("mat_sandstone_trim", (0.85, 0.69, 0.43), roughness=0.82)
    m_sand_dark = palette.get_index("mat_sandstone_dark", (0.71, 0.54, 0.31), roughness=0.86)
    m_gold = palette.get_index("mat_pyramidion_gold", (0.95, 0.76, 0.25), roughness=0.25, metallic=0.85)
    m_pillar = palette.get_index("mat_stone_pillar", (0.58, 0.44, 0.27), roughness=0.85)
    m_rune = palette.get_index("mat_rune_glow", (1.0, 0.74, 0.22), roughness=0.25, metallic=0.20,
                               emission_color=(1.0, 0.72, 0.20), emission_strength=2.2)
    m_void = palette.get_index("mat_tomb_void", (0.025, 0.020, 0.020), roughness=0.98)

    bm = bmesh.new()

    # Tỉ lệ Kim Tự Tháp 3x (~76m đáy, cao 46m):
    # Đáy thân ở z = 0.45m có nửa cạnh H_BASE = 37.0m (74m x 74m)
    # Chân chóp vàng ở z = 40.00m có nửa cạnh H_CAP = 4.90m (9.8m x 9.8m)
    # Đỉnh chóp vàng ở z = 46.00m (gần như thẳng 1 mặt phẳng dốc ~50.9 deg!)
    z_base = 0.45
    z_door_top = 7.40
    z_cap = 40.00
    z_apex = 46.00
    h_base = 37.00
    h_cap = 4.90
    slope = (h_base - h_cap) / (z_cap - z_base)  # 0.81163 m/m

    def half_at_z(zv):
        if zv <= z_cap:
            return h_base - (zv - z_base) * slope
        t = (zv - z_cap) / (z_apex - z_cap)
        return h_cap * (1.0 - t)

    h_door_top = half_at_z(z_door_top)  # ~31.36m
    door_hy = 3.80

    # -------------------------------------------------------------------------
    # 1. Bệ móng đá chữ U (76m x 76m, cao 0.45m) chừa hành lang Tây phẳng y in [-3.8, +3.8]
    # -------------------------------------------------------------------------
    add_box(bm, (6.5, 0.0, 0.225), (63.0, 76.0, 0.45), mat_idx=m_sand_dark)
    add_box(bm, (-31.5, 20.9, 0.225), (13.0, 34.2, 0.45), mat_idx=m_sand_dark)
    add_box(bm, (-31.5, -20.9, 0.225), (13.0, 34.2, 0.45), mat_idx=m_sand_dark)
    # Lối lát sàn đá mịn dẫn thẳng từ tiền sảnh vào tận hậu hầm x = -25.0
    add_box(bm, (-34.5, 0.0, 0.02), (19.0, 8.2, 0.04), mat_idx=m_adobe_dark)

    # -------------------------------------------------------------------------
    # 2. Thân Kim Tự Tháp dốc trơn (2 tầng khớp hoàn toàn cùng góc dốc + chóp vàng)
    # -------------------------------------------------------------------------
    # Tầng dưới: z = 0.45 .. 7.40, khoét cửa Tây |y| < 3.80
    _add_sloped_pyramid_band(bm, z_base, z_door_top, h_base, h_door_top, m_body, west_door_half_y=door_hy)
    # Tầng trên: z = 7.40 .. 40.00, 4 mặt dốc trơn liền mạch
    _add_sloped_pyramid_band(bm, z_door_top, z_cap, h_door_top, h_cap, m_body, west_door_half_y=None)

    # Vòng cổ viền sáng chuyển tiếp ở chân chóp vàng (z = 39.70 .. 40.10)
    h_collar_bot = half_at_z(39.70) + 0.14
    h_collar_top = half_at_z(40.10) + 0.14
    _add_sloped_pyramid_band(bm, 39.70, 40.10, h_collar_bot, h_collar_top, m_sand_trim)
    add_box(bm, (0.0, 0.0, 40.05), (h_cap * 2.02, h_cap * 2.02, 0.12), mat_idx=m_sand_trim)

    # Chóp Kim Tự Tháp Vàng (Pyramidion): z = 40.00 .. 46.00
    c_sw = (-h_cap, -h_cap, z_cap)
    c_se = (h_cap, -h_cap, z_cap)
    c_ne = (h_cap, h_cap, z_cap)
    c_nw = (-h_cap, h_cap, z_cap)
    p_apex = (0.0, 0.0, z_apex)
    _add_tri_outward(bm, c_sw, c_se, p_apex, m_gold)
    _add_tri_outward(bm, c_se, c_ne, p_apex, m_gold)
    _add_tri_outward(bm, c_ne, c_nw, p_apex, m_gold)
    _add_tri_outward(bm, c_nw, c_sw, p_apex, m_gold)

    # 3 đường chỉ đá ngang rất mảnh nhô 0.10m tạo nhịp thị giác trên 4 mặt dốc lớn
    for z_band in [16.0, 27.5]:
        hb = half_at_z(z_band - 0.16) + 0.10
        ht = half_at_z(z_band + 0.16) + 0.10
        _add_sloped_pyramid_band(bm, z_band - 0.16, z_band + 0.16, hb, ht, m_sand_trim)

    # 4 sống gờ góc chạy dọc 4 cạnh chéo từ đáy lên chóp vàng
    for sx in [-1.0, 1.0]:
        for sy in [-1.0, 1.0]:
            seg_count = 14
            for si in range(seg_count):
                t0 = si / seg_count
                t1 = (si + 1) / seg_count
                za = z_base + (z_cap - z_base) * t0
                zb = z_base + (z_cap - z_base) * t1
                zm = 0.5 * (za + zb)
                hm = half_at_z(zm) + 0.08
                dz_s = (zb - za) * 1.04
                # Dùng 4 hộp nhỏ mảnh nối tiếp hoặc thanh dọc mỗi bậc
                add_box(bm, (sx * hm, sy * hm, zm), (0.42, 0.42, dz_s), mat_idx=m_sand_dark)

    # -------------------------------------------------------------------------
    # 3. Hành lang Hầm Mộ tối bên trong cửa Tây (x = -38.0 .. -25.0, |y| <= 3.8, z = 0..7.4)
    # -------------------------------------------------------------------------
    # Vách Bắc & Nam bên trong hầm (ẩn gọn phía sau Pylon & Lanh-tô, không ló mép khỏi mặt dốc)
    add_box(bm, (-31.3, 4.05, 3.68), (13.4, 0.50, 7.36), mat_idx=m_pillar)
    add_box(bm, (-31.3, -4.05, 3.68), (13.4, 0.50, 7.36), mat_idx=m_pillar)
    # Trần hầm nối từ lanh-tô ngoài vào sâu bên trong
    add_box(bm, (-31.3, 0.0, 7.65), (13.4, 8.6, 0.60), mat_idx=m_sand_dark)
    # Vách hậu đen sâu thẳm ở cuối hành lang (x = -25.0)
    add_box(bm, (-25.0, 0.0, 3.70), (0.80, 7.80, 7.40), mat_idx=m_void)
    # Viền khung đá & chỉ vàng quanh vách trong cửa hầm
    for vy in [-3.76, 3.76]:
        add_box(bm, (-34.0, vy, 3.60), (0.50, 0.16, 7.00), mat_idx=m_sand_trim)
        add_box(bm, (-30.0, vy, 3.60), (0.50, 0.16, 7.00), mat_idx=m_sand_trim)

    # -------------------------------------------------------------------------
    # 4. Cổng Pylon Uy Nghi Phía Tây (x = -43.5 .. -32.5, |y| in [3.8, 9.4], cao 13.2m)
    # -------------------------------------------------------------------------
    for sy in [-1.0, 1.0]:
        py_c = sy * 6.60
        # Chân đế trụ Pylon
        add_box(bm, (-38.0, py_c, 0.45), (11.2, 5.8, 0.90), mat_idx=m_sand_dark)
        # Thân tháp Pylon vát nghiêng kiểu Ai Cập
        add_box(bm, (-38.0, py_c, 6.60), (10.8, 5.4, 11.40), mat_idx=m_sand_trim, top_scale=(0.86, 0.90))
        # Phào đỉnh Cavetto
        add_box(bm, (-38.0, py_c, 12.65), (10.0, 5.2, 0.70), mat_idx=m_sand_dark, top_scale=(1.08, 1.06))
        add_box(bm, (-38.0, py_c, 13.10), (10.4, 5.4, 0.25), mat_idx=m_gold)
        # Cột gờ nổi & dải phù điêu dọc mặt tiền Tây (-X)
        add_box(bm, (-43.35, py_c, 6.20), (0.36, 1.10, 9.80), mat_idx=m_gold)
        add_box(bm, (-43.48, py_c, 6.20), (0.18, 0.42, 8.60), mat_idx=m_rune)

    # Dầm Lanh-Tô khổng lồ nối 2 tháp Pylon (z = 7.35 .. 11.20)
    add_box(bm, (-37.0, 0.0, 9.28), (11.8, 8.8, 3.85), mat_idx=m_sand_trim, top_scale=(0.94, 1.0))
    add_box(bm, (-37.2, 0.0, 11.40), (11.4, 8.6, 0.45), mat_idx=m_sand_dark, top_scale=(1.04, 1.0))
    # Phù điêu Đĩa Mặt Trời Có Cánh trên mặt tiền lanh-tô Tây (-X)
    add_cylinder(bm, (-42.95, 0.0, 9.40), radius=0.95, height=0.45, segments=12, mat_idx=m_gold, axis='X')
    add_cylinder(bm, (-43.12, 0.0, 9.40), radius=0.58, height=0.22, segments=12, mat_idx=m_rune, axis='X')
    for sy in [-1.0, 1.0]:
        add_box(bm, (-42.85, sy * 2.15, 9.45), (0.36, 2.50, 0.75), mat_idx=m_gold)
        add_box(bm, (-42.85, sy * 2.35, 8.95), (0.30, 1.90, 0.30), mat_idx=m_sand_dark)
    # Thanh vòm khung cửa đá bên trong Pylon (x = -42.8 .. -37.0)
    add_box(bm, (-39.9, 0.0, 7.25), (5.8, 7.8, 0.45), mat_idx=m_sand_dark)

    # -------------------------------------------------------------------------
    # 5. Hai Đài Obelisk Phía Trước Cổng (x = -46.5, y = ±8.5, cao 11.5m)
    # -------------------------------------------------------------------------
    for sy in [-1.0, 1.0]:
        ox, oy = -46.5, sy * 8.50
        # Bệ 2 cấp
        add_box(bm, (ox, oy, 0.35), (2.70, 2.70, 0.70), mat_idx=m_sand_dark)
        add_box(bm, (ox, oy, 1.15), (2.10, 2.10, 0.90), mat_idx=m_pillar)
        # Thân tháp bút thuôn nhọn (z = 1.60 .. 9.80)
        add_box(bm, (ox, oy, 5.70), (1.35, 1.35, 8.20), mat_idx=m_sand_trim, top_scale=(0.64, 0.64))
        # Chỉ cổ phát sáng trước mũi vàng
        add_box(bm, (ox, oy, 9.85), (0.92, 0.92, 0.25), mat_idx=m_rune)
        # Mũi chóp vàng Obelisk (z = 9.98 .. 11.50)
        o_sw = (ox - 0.43, oy - 0.43, 9.98)
        o_se = (ox + 0.43, oy - 0.43, 9.98)
        o_ne = (ox + 0.43, oy + 0.43, 9.98)
        o_nw = (ox - 0.43, oy + 0.43, 9.98)
        o_top = (ox, oy, 11.50)
        _add_tri_outward(bm, o_sw, o_se, o_top, m_gold)
        _add_tri_outward(bm, o_se, o_ne, o_top, m_gold)
        _add_tri_outward(bm, o_ne, o_nw, o_top, m_gold)
        _add_tri_outward(bm, o_nw, o_sw, o_top, m_gold)

    mesh = bpy.data.meshes.new("PyramidSteppedShell")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("PyramidSteppedShell", mesh)
    bpy.context.collection.objects.link(obj)
    palette.apply_to_object(obj)
    ensure_ground_pivot(obj)
    export_glb(obj, filepath)


# =============================================================================
# Main Driver
# =============================================================================

def main():
    kit_dir = os.path.dirname(os.path.abspath(__file__))
    print(f"Building desert v3 architecture models into: {kit_dir}")

    cli_args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only_pyramid = "--only-pyramid" in cli_args

    if only_pyramid:
        build_pyramid_stepped_shell(os.path.join(kit_dir, "pyramid_stepped_shell.glb"))
        print("PYRAMID MODEL REGENERATED SUCCESSFULLY!")
        return

    build_adobe_house_1f(os.path.join(kit_dir, "adobe_house_1f.glb"))
    build_adobe_house_2f(os.path.join(kit_dir, "adobe_house_2f.glb"))
    build_adobe_bazaar_shop(os.path.join(kit_dir, "adobe_bazaar_shop.glb"))
    build_adobe_gate_tower(os.path.join(kit_dir, "adobe_gate_tower.glb"))
    build_desert_dry_well(os.path.join(kit_dir, "desert_dry_well.glb"))
    build_ancient_watchtower(os.path.join(kit_dir, "ancient_watchtower.glb"))
    build_sandstone_temple(os.path.join(kit_dir, "sandstone_temple.glb"))
    build_purple_ancient_gate(os.path.join(kit_dir, "purple_ancient_gate.glb"))
    build_pyramid_stepped_shell(os.path.join(kit_dir, "pyramid_stepped_shell.glb"))

    print("ALL 9 DESERT V3 ARCHITECTURE MODELS GENERATED SUCCESSFULLY!")


if __name__ == "__main__":
    main()
