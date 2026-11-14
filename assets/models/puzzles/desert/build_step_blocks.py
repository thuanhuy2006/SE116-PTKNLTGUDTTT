"""
Script xây dựng mô hình 3D cho DesertStepBlock (Khối 1 ô 2.0m và Khối 2 ô 4.0m) bằng Blender 5.2.
Phong cách: Kiến trúc sa thạch sa mạc cổ đại, nẹp đồng cổ đinh tán, rãnh cổ tự và phù điêu ngọc lam phát sáng.
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler, Matrix

# ==========================================
# 1. KHỞI TẠO VÀ CẤU HÌNH RENDER
# ==========================================
bpy.ops.wm.read_factory_settings(use_empty=True)

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 18
scene.cycles.use_denoising = True
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.film_transparent = False

# Bầu trời sa mạc
world = bpy.data.worlds.new("DesertWorld")
scene.world = world
world.use_nodes = True
bg_node = world.node_tree.nodes.get("Background")
if bg_node:
    bg_node.inputs["Color"].default_value = (0.06, 0.05, 0.04, 1.0)
    bg_node.inputs["Strength"].default_value = 0.5


# ==========================================
# 2. VẬT LIỆU PBR CHUẨN SA MẠC CỔ ĐẠI (TEXTURES CHÂN THỰC)
# ==========================================
TEX_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\textures"

def create_materials():
    materials = {}

    tex_main_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_main.png"))
    tex_dark_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_dark.png"))
    tex_bronze_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_ancient_bronze.png"))
    tex_rune_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_cyan_rune.png"))

    # 1. Mat_Sandstone_Main (Sa thạch thân khối vàng ấm phong hóa có vân thớ)
    mat_main = bpy.data.materials.new(name="Mat_Sandstone_Main")
    mat_main.use_nodes = True
    nodes_m = mat_main.node_tree.nodes
    links_m = mat_main.node_tree.links
    bsdf_m = nodes_m.get("Principled BSDF")
    bsdf_m.inputs["Roughness"].default_value = 0.88
    bsdf_m.inputs["Metallic"].default_value = 0.0
    tex_node_m = nodes_m.new('ShaderNodeTexImage')
    tex_node_m.image = tex_main_img
    links_m.new(tex_node_m.outputs['Color'], bsdf_m.inputs['Base Color'])
    materials["main"] = mat_main

    # 2. Mat_Sandstone_Dark (Sa thạch sẫm đục đẽo cho chân đế & nắp)
    mat_dark = bpy.data.materials.new(name="Mat_Sandstone_Dark")
    mat_dark.use_nodes = True
    nodes_d = mat_dark.node_tree.nodes
    links_d = mat_dark.node_tree.links
    bsdf_d = nodes_d.get("Principled BSDF")
    bsdf_d.inputs["Roughness"].default_value = 0.92
    bsdf_d.inputs["Metallic"].default_value = 0.0
    tex_node_d = nodes_d.new('ShaderNodeTexImage')
    tex_node_d.image = tex_dark_img
    links_d.new(tex_node_d.outputs['Color'], bsdf_d.inputs['Base Color'])
    materials["dark"] = mat_dark

    # 3. Mat_Ancient_Bronze (Đồng cổ viền góc & đai chịu lực)
    mat_bronze = bpy.data.materials.new(name="Mat_Ancient_Bronze")
    mat_bronze.use_nodes = True
    nodes_b = mat_bronze.node_tree.nodes
    links_b = mat_bronze.node_tree.links
    bsdf_b = nodes_b.get("Principled BSDF")
    bsdf_b.inputs["Roughness"].default_value = 0.42
    bsdf_b.inputs["Metallic"].default_value = 0.85
    tex_node_b = nodes_b.new('ShaderNodeTexImage')
    tex_node_b.image = tex_bronze_img
    links_b.new(tex_node_b.outputs['Color'], bsdf_b.inputs['Base Color'])
    materials["bronze"] = mat_bronze

    # 4. Mat_Runic_Turquoise (Cổ tự ngọc lam phát quang)
    mat_rune = bpy.data.materials.new(name="Mat_Runic_Turquoise")
    mat_rune.use_nodes = True
    nodes_r = mat_rune.node_tree.nodes
    links_r = mat_rune.node_tree.links
    bsdf_r = nodes_r.get("Principled BSDF")
    bsdf_r.inputs["Roughness"].default_value = 0.20
    bsdf_r.inputs["Metallic"].default_value = 0.0
    tex_node_r = nodes_r.new('ShaderNodeTexImage')
    tex_node_r.image = tex_rune_img
    links_r.new(tex_node_r.outputs['Color'], bsdf_r.inputs['Base Color'])
    links_r.new(tex_node_r.outputs['Color'], bsdf_r.inputs['Emission Color'])
    bsdf_r.inputs["Emission Strength"].default_value = 3.6
    materials["rune"] = mat_rune

    return materials

mats = create_materials()


# ==========================================
# 3. CÁC HÀM TẠO MESH HÌNH HỌC VỚI UV MAPPING
# ==========================================
def add_beveled_box(collection, name, size, location, material, bevel_width=0.03, bevel_segments=2):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    
    if bevel_width > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel_width, segments=bevel_segments, profile=0.5, affect='EDGES')

    # Box-projected UV mapping (tỉ lệ 2.0m = 1.0 UV)
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        norm = face.normal
        ax = abs(norm.x)
        ay = abs(norm.y)
        az = abs(norm.z)
        for loop in face.loops:
            co = loop.vert.co
            if ax >= ay and ax >= az:
                u, v = co.y, co.z
            elif ay >= ax and ay >= az:
                u, v = co.x, co.z
            else:
                u, v = co.x, co.y
            loop[uv_layer].uv = (u * 0.5, v * 0.5)

    bm.to_mesh(mesh)
    bm.free()

    obj.location = location
    obj.data.materials.append(material)
    return obj


def add_corner_bracket_set(collection, name_prefix, ox, hw, z_pos):
    """
    Tạo 4 bộ nẹp góc kim loại đồng cổ chữ L có đinh tán ở 4 góc đứng của khối đá.
    hw = nửa chiều rộng khối thân (0.91m).
    """
    thick = 0.024
    arm_len = 0.20
    h = 0.22

    corners = [
        # (+X, +Y)
        ("PP", 
         (ox + hw + thick*0.5, hw - arm_len*0.5), (thick, arm_len, h),
         (ox + hw - arm_len*0.5, hw + thick*0.5), (arm_len, thick, h),
         1, 1),
        # (-X, +Y)
        ("NP",
         (ox - hw - thick*0.5, hw - arm_len*0.5), (thick, arm_len, h),
         (ox - hw + arm_len*0.5, hw + thick*0.5), (arm_len, thick, h),
         -1, 1),
        # (-X, -Y)
        ("NN",
         (ox - hw - thick*0.5, -hw + arm_len*0.5), (thick, arm_len, h),
         (ox - hw + arm_len*0.5, -hw - thick*0.5), (arm_len, thick, h),
         -1, -1),
        # (+X, -Y)
        ("PN",
         (ox + hw + thick*0.5, -hw + arm_len*0.5), (thick, arm_len, h),
         (ox + hw - arm_len*0.5, -hw - thick*0.5), (arm_len, thick, h),
         1, -1)
    ]

    for tag, pos_cx, size_cx, pos_cy, size_cy, dir_x, dir_y in corners:
        add_beveled_box(collection, f"{name_prefix}_CX_{tag}", size_cx, (pos_cx[0], pos_cx[1], z_pos), mats["bronze"], 0.006)
        add_beveled_box(collection, f"{name_prefix}_CY_{tag}", size_cy, (pos_cy[0], pos_cy[1], z_pos), mats["bronze"], 0.006)

        # 2 đinh tán nhỏ trên cánh X
        for dz in [-0.06, 0.06]:
            add_beveled_box(collection, f"{name_prefix}_RivetX_{tag}", (0.012, 0.022, 0.022), 
                           (pos_cx[0] + dir_x * (thick*0.5 + 0.005), pos_cx[1] - dir_y * 0.04, z_pos + dz), mats["bronze"], 0.004)
        # 2 đinh tán nhỏ trên cánh Y
        for dz in [-0.06, 0.06]:
            add_beveled_box(collection, f"{name_prefix}_RivetY_{tag}", (0.022, 0.012, 0.022), 
                           (pos_cy[0] - dir_x * 0.04, pos_cy[1] + dir_y * (thick*0.5 + 0.005), z_pos + dz), mats["bronze"], 0.004)


def add_sun_relief_emblem(collection, name, center_pos, face_axis):
    """
    Tạo phù điêu Mặt trời Cổ tự Sa mạc (Desert Sun Glyph):
    - Đĩa bát giác đồng cổ phẳng (ép sát mặt đá)
    - 4 tia năng lượng chữ thập ngọc lam phát sáng
    - Kim cương ngọc lam ở trung tâm
    """
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)

    bm = bmesh.new()

    # 1. Đĩa đế bát giác bằng đồng cổ (dày 0.014m, bán kính 0.22m)
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8, radius1=0.22, radius2=0.22, depth=0.014)

    # 2. Tia ngang phát quang ngọc lam (dài 0.38m, rộng 0.042m, dày 0.018m)
    mat_h = Matrix.Translation((0, 0, 0.005)) @ Matrix.Diagonal((0.38, 0.042, 0.018, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat_h)

    # 3. Tia dọc phát quang ngọc lam (dài 0.38m, rộng 0.042m, dày 0.018m)
    mat_v = Matrix.Translation((0, 0, 0.005)) @ Matrix.Diagonal((0.042, 0.38, 0.018, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat_v)

    # 4. Kim cương ngọc lam trung tâm (xoay 45 độ, cạnh 0.12m)
    mat_d = Matrix.Translation((0, 0, 0.008)) @ Matrix.Rotation(math.radians(45), 4, 'Z') @ Matrix.Diagonal((0.12, 0.12, 0.022, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat_d)

    bm.to_mesh(mesh)
    bm.free()

    obj.data.materials.append(mats["bronze"])
    obj.data.materials.append(mats["rune"])

    for poly in obj.data.polygons:
        if poly.center.z > 0.003:
            poly.material_index = 1
        else:
            poly.material_index = 0

    obj.location = center_pos

    # Góc xoay theo hướng mặt: normal hướng ra ngoài, up hướng lên +Z thế giới
    eulers = {
        '+Y': Euler((math.radians(90), 0, math.radians(180)), 'XYZ'),
        '-Y': Euler((math.radians(90), 0, 0), 'XYZ'),
        '+X': Euler((math.radians(90), 0, math.radians(90)), 'XYZ'),
        '-X': Euler((math.radians(90), 0, math.radians(-90)), 'XYZ'),
        '+Z': Euler((0, 0, 0), 'XYZ')
    }
    obj.rotation_euler = eulers.get(face_axis, Euler((0, 0, 0), 'XYZ'))
    return obj


# ==========================================
# 4. XÂY DỰNG KHỐI 1 Ô (DesertStepBlock_1Cell)
# ==========================================
col_1cell = bpy.data.collections.new("DesertStepBlock_1Cell")
scene.collection.children.link(col_1cell)

def build_1cell(ox=-1.8):
    hw = 1.82 * 0.5 # 0.91m
    
    # 1. Chân đế 2 cấp giật tầng:
    # Cấp 1 (sát sàn): 1.96m x 1.96m x 0.12m (Z = 0.06)
    add_beveled_box(col_1cell, "Base_Tier1_1C", (1.96, 1.96, 0.12), (ox, 0.0, 0.06), mats["dark"], 0.02)
    # Cấp 2: 1.88m x 1.88m x 0.14m (Z = 0.19)
    add_beveled_box(col_1cell, "Base_Tier2_1C", (1.88, 1.88, 0.14), (ox, 0.0, 0.19), mats["dark"], 0.02)

    # 2. Thân sa thạch chính: Z = 0.26 -> 1.74 (tâm Z = 1.0, cao 1.48)
    add_beveled_box(col_1cell, "Body_Sandstone_1C", (1.82, 1.82, 1.48), (ox, 0.0, 1.0), mats["main"], 0.04)

    # 3. Nắp đỉnh 2 cấp giật tầng:
    # Cấp dưới: 1.88m x 1.88m x 0.14m (Z = 1.81)
    add_beveled_box(col_1cell, "Cap_Tier1_1C", (1.88, 1.88, 0.14), (ox, 0.0, 1.81), mats["dark"], 0.02)
    # Cấp đỉnh phẳng hoàn toàn để đứng: 1.96m x 1.96m x 0.12m (Z = 1.94, đỉnh chạm đúng Z = 2.0)
    add_beveled_box(col_1cell, "Cap_Tier2_1C", (1.96, 1.96, 0.12), (ox, 0.0, 1.94), mats["dark"], 0.02)

    # Phù điêu mặt trời trên nắp đỉnh phẳng (khảm mỏng chạm đỉnh Z = 2.0)
    add_sun_relief_emblem(col_1cell, "Top_Emblem_1C", (ox, 0.0, 2.002), '+Z')

    # 4. Rãnh đai Rune ngọc lam chạy ngang giữa thân khối (Z = 1.0)
    add_beveled_box(col_1cell, "Bronze_Belt_Upper_1C", (1.84, 1.84, 0.035), (ox, 0.0, 1.07), mats["bronze"], 0.008)
    add_beveled_box(col_1cell, "Bronze_Belt_Lower_1C", (1.84, 1.84, 0.035), (ox, 0.0, 0.93), mats["bronze"], 0.008)
    add_beveled_box(col_1cell, "Rune_Band_1C", (1.832, 1.832, 0.105), (ox, 0.0, 1.0), mats["rune"], 0.01)

    # 5. Phù điêu Mặt trời Sa mạc phát quang ở 4 mặt bên tại Z = 1.0:
    add_sun_relief_emblem(col_1cell, "Emblem_PY_1C", (ox, hw + 0.008, 1.0), '+Y')
    add_sun_relief_emblem(col_1cell, "Emblem_NY_1C", (ox, -hw - 0.008, 1.0), '-Y')
    add_sun_relief_emblem(col_1cell, "Emblem_PX_1C", (ox + hw + 0.008, 0.0, 1.0), '+X')
    add_sun_relief_emblem(col_1cell, "Emblem_NX_1C", (ox - hw - 0.008, 0.0, 1.0), '-X')

    # 6. Nẹp đồng đinh tán ở 4 góc đứng (2 tầng: Z = 0.45 và Z = 1.55)
    add_corner_bracket_set(col_1cell, "Bracket_1C_Bottom", ox, hw, 0.45)
    add_corner_bracket_set(col_1cell, "Bracket_1C_Top", ox, hw, 1.55)


# ==========================================
# 5. XÂY DỰNG KHỐI 2 Ô (DesertStepBlock_2Cell)
# ==========================================
col_2cell = bpy.data.collections.new("DesertStepBlock_2Cell")
scene.collection.children.link(col_2cell)

def build_2cell(ox=1.8):
    hw = 1.82 * 0.5 # 0.91m

    # 1. Chân đế 2 cấp (Z = 0 -> 0.26)
    add_beveled_box(col_2cell, "Base_Tier1_2C", (1.96, 1.96, 0.12), (ox, 0.0, 0.06), mats["dark"], 0.02)
    add_beveled_box(col_2cell, "Base_Tier2_2C", (1.88, 1.88, 0.14), (ox, 0.0, 0.19), mats["dark"], 0.02)

    # 2. Thân khối sa thạch TẦNG 1: Z = 0.26 -> 1.85 (tâm Z = 1.055, cao 1.59)
    add_beveled_box(col_2cell, "Body_Tier1_2C", (1.82, 1.82, 1.59), (ox, 0.0, 1.055), mats["main"], 0.04)

    # Rãnh đai Rune tầng 1 (Z = 1.05)
    add_beveled_box(col_2cell, "Bronze_Belt_Up_T1_2C", (1.84, 1.84, 0.035), (ox, 0.0, 1.12), mats["bronze"], 0.008)
    add_beveled_box(col_2cell, "Bronze_Belt_Lo_T1_2C", (1.84, 1.84, 0.035), (ox, 0.0, 0.98), mats["bronze"], 0.008)
    add_beveled_box(col_2cell, "Rune_Band_T1_2C", (1.832, 1.832, 0.105), (ox, 0.0, 1.05), mats["rune"], 0.01)

    # 3. ĐAI ĐỒNG TRUNG TÂM NỐI 2 TẦNG (Heavy Central Belt): Z = 1.85 -> 2.15 (tâm Z = 2.0, cao 0.30)
    add_beveled_box(col_2cell, "Central_Belt_Bronze_2C", (1.90, 1.90, 0.30), (ox, 0.0, 2.0), mats["bronze"], 0.02)
    add_beveled_box(col_2cell, "Central_Belt_Rune_2C", (1.91, 1.91, 0.08), (ox, 0.0, 2.0), mats["rune"], 0.01)

    # Phù điêu tâm ở 4 mặt đai đồng trung tâm (Z = 2.0, hw_belt = 0.95m)
    hw_belt = 0.95
    add_sun_relief_emblem(col_2cell, "Belt_Emblem_PY_2C", (ox, hw_belt + 0.008, 2.0), '+Y')
    add_sun_relief_emblem(col_2cell, "Belt_Emblem_NY_2C", (ox, -hw_belt - 0.008, 2.0), '-Y')
    add_sun_relief_emblem(col_2cell, "Belt_Emblem_PX_2C", (ox + hw_belt + 0.008, 0.0, 2.0), '+X')
    add_sun_relief_emblem(col_2cell, "Belt_Emblem_NX_2C", (ox - hw_belt - 0.008, 0.0, 2.0), '-X')

    # 4. Thân khối sa thạch TẦNG 2: Z = 2.15 -> 3.74 (tâm Z = 2.945, cao 1.59)
    add_beveled_box(col_2cell, "Body_Tier2_2C", (1.82, 1.82, 1.59), (ox, 0.0, 2.945), mats["main"], 0.04)

    # Rãnh đai Rune tầng 2 (Z = 2.95)
    add_beveled_box(col_2cell, "Bronze_Belt_Up_T2_2C", (1.84, 1.84, 0.035), (ox, 0.0, 3.02), mats["bronze"], 0.008)
    add_beveled_box(col_2cell, "Bronze_Belt_Lo_T2_2C", (1.84, 1.84, 0.035), (ox, 0.0, 2.88), mats["bronze"], 0.008)
    add_beveled_box(col_2cell, "Rune_Band_T2_2C", (1.832, 1.832, 0.105), (ox, 0.0, 2.95), mats["rune"], 0.01)

    # 5. Nắp đỉnh 2 cấp (đỉnh phẳng ở Z = 4.0m):
    add_beveled_box(col_2cell, "Cap_Tier1_2C", (1.88, 1.88, 0.14), (ox, 0.0, 3.81), mats["dark"], 0.02)
    add_beveled_box(col_2cell, "Cap_Tier2_2C", (1.96, 1.96, 0.12), (ox, 0.0, 3.94), mats["dark"], 0.02)
    add_sun_relief_emblem(col_2cell, "Top_Emblem_2C", (ox, 0.0, 4.002), '+Z')

    # 6. Nẹp đồng đinh tán ở các góc:
    add_corner_bracket_set(col_2cell, "Bracket_2C_T1_Lo", ox, hw, 0.45)
    add_corner_bracket_set(col_2cell, "Bracket_2C_T1_Hi", ox, hw, 1.65)
    add_corner_bracket_set(col_2cell, "Bracket_2C_T2_Lo", ox, hw, 2.35)
    add_corner_bracket_set(col_2cell, "Bracket_2C_T2_Hi", ox, hw, 3.55)


# Thực hiện tạo mô hình
build_1cell(-1.8)
build_2cell(1.8)


# ==========================================
# 6. SÂN KHẤU, ĐÈN & CAMERA STUDIO
# ==========================================
col_stage = bpy.data.collections.new("StudioStage")
scene.collection.children.link(col_stage)

# Sàn cát sa mạc
mat_sand = bpy.data.materials.new(name="Mat_Desert_Sand")
mat_sand.use_nodes = True
nodes_s = mat_sand.node_tree.nodes
links_s = mat_sand.node_tree.links
bsdf_s = nodes_s.get("Principled BSDF")

noise_s = nodes_s.new('ShaderNodeTexNoise')
noise_s.inputs['Scale'].default_value = 20.0
ramp_s = nodes_s.new('ShaderNodeValToRGB')
ramp_s.color_ramp.elements[0].color = (0.76, 0.62, 0.42, 1.0)
ramp_s.color_ramp.elements[1].color = (0.86, 0.74, 0.54, 1.0)
links_s.new(noise_s.outputs['Fac'], ramp_s.inputs['Fac'])
links_s.new(ramp_s.outputs['Color'], bsdf_s.inputs['Base Color'])
bsdf_s.inputs['Roughness'].default_value = 0.95

floor = add_beveled_box(col_stage, "Floor_Sand", (40.0, 40.0, 0.2), (0.0, 0.0, -0.1), mat_sand, 0.0)

# Đèn Mặt trời sa mạc (Sun Key Light): Đổ bóng ấm áp
sun_data = bpy.data.lights.new(name="Sun_Desert", type='SUN')
sun_data.energy = 5.5
sun_data.color = (1.0, 0.94, 0.82)
sun_obj = bpy.data.objects.new("Sun_Desert", sun_data)
col_stage.objects.link(sun_obj)
sun_obj.location = (8.0, -12.0, 16.0)
sun_obj.rotation_euler = Euler((math.radians(52), math.radians(12), math.radians(32)), 'XYZ')

# Đèn phản xạ Bầu trời (Fill Sky Light)
fill_data = bpy.data.lights.new(name="Fill_Sky", type='AREA')
fill_data.energy = 200.0
fill_data.size = 12.0
fill_data.color = (0.72, 0.84, 1.0)
fill_obj = bpy.data.objects.new("Fill_Sky", fill_data)
col_stage.objects.link(fill_obj)
fill_obj.location = (-8.0, -10.0, 10.0)
fill_obj.rotation_euler = Euler((math.radians(50), 0, math.radians(-38)), 'XYZ')

# Đèn viền sau (Rim Light): Tôn rõ mép cạnh
rim_data = bpy.data.lights.new(name="Rim_Light", type='AREA')
rim_data.energy = 360.0
rim_data.size = 10.0
rim_data.color = (1.0, 0.86, 0.65)
rim_obj = bpy.data.objects.new("Rim_Light", rim_data)
col_stage.objects.link(rim_obj)
rim_obj.location = (0.0, 12.0, 8.0)
rim_obj.rotation_euler = Euler((math.radians(-42), 0, math.radians(180)), 'XYZ')

# Camera
cam_data = bpy.data.cameras.new("StudioCamera")
cam_data.lens = 50.0
cam_obj = bpy.data.objects.new("StudioCamera", cam_data)
col_stage.objects.link(cam_obj)
scene.camera = cam_obj

def setup_camera(cam, loc, target):
    cam.location = loc
    direction = Vector(target) - Vector(loc)
    rot_quat = direction.to_track_quat('-Z', 'Y')
    cam.rotation_euler = rot_quat.to_euler('XYZ')


# ==========================================
# 7. LƯU .BLEND VÀ RENDER CÁC GÓC DUYỆT
# ==========================================
output_blend = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_step_block.blend"
output_renders_dir = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\renders"
os.makedirs(output_renders_dir, exist_ok=True)

# Lưu .blend
bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print(f"[OK] Saved .blend to: {output_blend}")

# 1. Render Toàn cảnh (Overview Perspective): Bao trọn cả 2 khối từ chân đến đỉnh và mặt sàn
setup_camera(cam_obj, (0.0, -13.0, 5.2), (0.0, 0.0, 1.8))
scene.render.filepath = os.path.join(output_renders_dir, "render_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered overview to {scene.render.filepath}")

# 2. Render Cận cảnh Khối 1 ô (1-Cell Closeup 3/4 View)
setup_camera(cam_obj, (-1.8 - 2.6, -3.0, 2.3), (-1.8, 0.0, 1.0))
scene.render.filepath = os.path.join(output_renders_dir, "render_1cell_closeup.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered 1-cell closeup to {scene.render.filepath}")

# 3. Render Cận cảnh Khối 2 ô (2-Cell Closeup 3/4 View)
setup_camera(cam_obj, (1.8 - 4.2, -5.2, 4.0), (1.8, 0.0, 2.0))
scene.render.filepath = os.path.join(output_renders_dir, "render_2cell_closeup.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered 2-cell closeup to {scene.render.filepath}")

print("[STEP BLOCKS BUILD & RENDER COMPLETE]")
