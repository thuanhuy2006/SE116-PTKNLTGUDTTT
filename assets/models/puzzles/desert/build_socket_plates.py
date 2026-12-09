"""
Script xây dựng mô hình 3D cho DesertSocketPlate (Bệ cắm khối đá sa mạc 1 ô và 2 ô) bằng Blender 5.2.
Phong cách: Bệ đá sa thạch cổ đại âm sàn có gờ vát cạnh, lòng ổ cắm thụt sâu (recessed basin),
cữ khóa đồng cổ đinh tán ở 4 góc, hệ thống mạch dẫn cổ tự và phù điêu Mặt trời Sa mạc phát quang.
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

    # 1. Mat_Sandstone_Main (Sa thạch lòng bệ vàng ấm phong hóa có vân thớ)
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

    # 2. Mat_Sandstone_Dark (Sa thạch sẫm cho gờ viền ngoài bệ)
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

    # 3. Mat_Ancient_Bronze (Đồng cổ cho cữ nẹp góc và đĩa huy hiệu)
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

    # 4. Mat_Runic_Turquoise (Cổ tự ngọc lam phát quang - Active)
    mat_rune = bpy.data.materials.new(name="Mat_Runic_Turquoise")
    mat_rune.use_nodes = True
    nodes_r = mat_rune.node_tree.nodes
    links_r = mat_rune.node_tree.links
    bsdf_r = nodes_r.get("Principled BSDF")
    bsdf_r.inputs["Roughness"].default_value = 0.15
    bsdf_r.inputs["Metallic"].default_value = 0.0
    tex_node_r = nodes_r.new('ShaderNodeTexImage')
    tex_node_r.image = tex_rune_img
    links_r.new(tex_node_r.outputs['Color'], bsdf_r.inputs['Base Color'])
    links_r.new(tex_node_r.outputs['Color'], bsdf_r.inputs['Emission Color'])
    bsdf_r.inputs["Emission Strength"].default_value = 4.5
    materials["rune"] = mat_rune

    # 5. Mat_Runic_Gold (Cổ tự hoàng kim hổ phách cho vòng trong bệ 2 ô)
    mat_gold = bpy.data.materials.new(name="Mat_Runic_Gold")
    mat_gold.use_nodes = True
    bsdf_g = mat_gold.node_tree.nodes.get("Principled BSDF")
    bsdf_g.inputs["Base Color"].default_value = (0.98, 0.76, 0.18, 1.0)
    bsdf_g.inputs["Emission Color"].default_value = (1.0, 0.80, 0.20, 1.0)
    bsdf_g.inputs["Emission Strength"].default_value = 5.0
    bsdf_g.inputs["Roughness"].default_value = 0.18
    materials["gold"] = mat_gold

    # 6. Mat_Runic_Dormant (Cổ tự trạng thái chờ/chưa kích hoạt)
    mat_dormant = bpy.data.materials.new(name="Mat_Runic_Dormant")
    mat_dormant.use_nodes = True
    bsdf_dm = mat_dormant.node_tree.nodes.get("Principled BSDF")
    bsdf_dm.inputs["Base Color"].default_value = (0.14, 0.42, 0.40, 1.0)
    bsdf_dm.inputs["Emission Color"].default_value = (0.12, 0.48, 0.45, 1.0)
    bsdf_dm.inputs["Emission Strength"].default_value = 0.65
    bsdf_dm.inputs["Roughness"].default_value = 0.35
    materials["dormant"] = mat_dormant

    return materials

mats = create_materials()


# ==========================================
# 3. CÁC HÀM TẠO MESH HÌNH HỌC VỚI UV MAPPING
# ==========================================
def add_beveled_box(collection, name, size, location, material, bevel_width=0.02, bevel_segments=2):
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

    bm.to_mesh(mesh)
    bm.free()

    obj.location = location
    obj.data.materials.append(material)
    return obj


def add_socket_structure(collection, name_prefix, ox):
    """
    Tạo kết cấu lòng ổ cắm sa thạch âm sàn (Recessed Socket Basin):
    - Khung đế dưới sát cát: 2.44m x 2.44m x 0.04m (Z = 0.02)
    - 4 gờ viền thành đá sa thạch sẫm (Outer Curbs): bao quanh, tạo thành lòng rãnh 2.02m x 2.02m, cao 0.10m (Z = 0.07, đỉnh tại Z = 0.12)
    - Đáy lòng ổ cắm (Socket Basin Floor): 2.02m x 2.02m x 0.04m (Z = 0.04, mặt đáy tại Z = 0.06 -> thụt sâu 0.06m)
    """
    # 1. Đế móng dưới
    add_beveled_box(collection, f"{name_prefix}_SubBase", (2.44, 2.44, 0.04), (ox, 0.0, 0.02), mats["dark"], 0.015)

    # 2. 4 gờ thành đá bao quanh lòng ổ (dày 0.21m, cao 0.08m, mặt trên Z = 0.10)
    curb_thick = 0.21
    curb_h = 0.08
    z_curb = 0.06  # từ Z = 0.02 đến Z = 0.10
    add_beveled_box(collection, f"{name_prefix}_Curb_N", (2.44, curb_thick, curb_h), (ox, 1.01 + curb_thick*0.5, z_curb), mats["dark"], 0.02)
    add_beveled_box(collection, f"{name_prefix}_Curb_S", (2.44, curb_thick, curb_h), (ox, -1.01 - curb_thick*0.5, z_curb), mats["dark"], 0.02)
    add_beveled_box(collection, f"{name_prefix}_Curb_E", (curb_thick, 2.02, curb_h), (ox + 1.01 + curb_thick*0.5, 0.0, z_curb), mats["dark"], 0.02)
    add_beveled_box(collection, f"{name_prefix}_Curb_W", (curb_thick, 2.02, curb_h), (ox - 1.01 - curb_thick*0.5, 0.0, z_curb), mats["dark"], 0.02)

    # 3. Mặt sàn lòng ổ sa thạch sáng (Z = 0.02 -> 0.055, mặt trên tại Z = 0.055)
    add_beveled_box(collection, f"{name_prefix}_Floor", (2.02, 2.02, 0.035), (ox, 0.0, 0.0375), mats["main"], 0.01)


def add_socket_corner_guides(collection, name_prefix, ox, hw, z_pos):
    """
    Tạo 4 cữ đồng cổ chữ L gia cố tại 4 góc trong của lòng ổ (hw = 1.01m).
    Ôm lấy thành góc, có đinh tán đồng nổi đối xứng.
    """
    thick = 0.032
    arm_len = 0.26
    h = 0.065

    corners = [
        # (+X, +Y)
        ("PP", (ox + hw - thick*0.5, hw - arm_len*0.5), (thick, arm_len, h),
               (ox + hw - arm_len*0.5, hw - thick*0.5), (arm_len, thick, h), -1, -1),
        # (-X, +Y)
        ("NP", (ox - hw + thick*0.5, hw - arm_len*0.5), (thick, arm_len, h),
               (ox - hw + arm_len*0.5, hw - thick*0.5), (arm_len, thick, h), 1, -1),
        # (-X, -Y)
        ("NN", (ox - hw + thick*0.5, -hw + arm_len*0.5), (thick, arm_len, h),
               (ox - hw + arm_len*0.5, -hw + thick*0.5), (arm_len, thick, h), 1, 1),
        # (+X, -Y)
        ("PN", (ox + hw - thick*0.5, -hw + arm_len*0.5), (thick, arm_len, h),
               (ox + hw - arm_len*0.5, -hw + thick*0.5), (arm_len, thick, h), -1, 1)
    ]

    for tag, pos_cx, size_cx, pos_cy, size_cy, dir_x, dir_y in corners:
        add_beveled_box(collection, f"{name_prefix}_GuideX_{tag}", size_cx, (pos_cx[0], pos_cx[1], z_pos), mats["bronze"], 0.006)
        add_beveled_box(collection, f"{name_prefix}_GuideY_{tag}", size_cy, (pos_cy[0], pos_cy[1], z_pos), mats["bronze"], 0.006)

        # Đinh tán tròn nổi ở đầu mỗi cánh
        add_beveled_box(collection, f"{name_prefix}_RivetX_{tag}", (0.016, 0.022, 0.022), 
                       (pos_cx[0] + dir_x * (thick*0.5 + 0.005), pos_cx[1] - dir_y * (arm_len*0.5 - 0.04), z_pos + 0.01), mats["bronze"], 0.004)
        add_beveled_box(collection, f"{name_prefix}_RivetY_{tag}", (0.022, 0.016, 0.022), 
                       (pos_cy[0] - dir_x * (arm_len*0.5 - 0.04), pos_cy[1] + dir_y * (thick*0.5 + 0.005), z_pos + 0.01), mats["bronze"], 0.004)


def add_runic_square_ring(collection, name, ox, radius, width, z_pos, rune_mat):
    """
    Tạo rãnh mạch cổ tự hình vuông phát quang trên sàn lòng ổ cắm (z_pos = 0.057).
    """
    h = 0.008
    add_beveled_box(collection, f"{name}_North", (radius * 2.0, width, h), (ox, radius - width*0.5, z_pos), rune_mat, 0.002)
    add_beveled_box(collection, f"{name}_South", (radius * 2.0, width, h), (ox, -radius + width*0.5, z_pos), rune_mat, 0.002)
    add_beveled_box(collection, f"{name}_East", (width, (radius - width) * 2.0, h), (ox + radius - width*0.5, 0.0, z_pos), rune_mat, 0.002)
    add_beveled_box(collection, f"{name}_West", (width, (radius - width) * 2.0, h), (ox - radius + width*0.5, 0.0, z_pos), rune_mat, 0.002)


def add_central_sun_socket(collection, name, ox, z_pos, rune_mat):
    """
    Huy hiệu Mặt trời Sa mạc đĩa đồng khảm ngọc lam ở trung tâm sàn lòng ổ.
    """
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)

    bm = bmesh.new()

    # 1. Đĩa đế bát giác bằng đồng cổ (bán kính 0.32m, dày 0.012m)
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8, radius1=0.32, radius2=0.32, depth=0.012)

    # 2. Tia năng lượng phát quang chữ thập (dài 0.54m, rộng 0.055m, dày 0.016m)
    mat_h = Matrix.Translation((0, 0, 0.004)) @ Matrix.Diagonal((0.54, 0.055, 0.016, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat_h)

    mat_v = Matrix.Translation((0, 0, 0.004)) @ Matrix.Diagonal((0.055, 0.54, 0.016, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat_v)

    # 3. Kim cương ngọc lam ở trung tâm (cạnh 0.16m, xoay 45 độ)
    mat_d = Matrix.Translation((0, 0, 0.007)) @ Matrix.Rotation(math.radians(45), 4, 'Z') @ Matrix.Diagonal((0.16, 0.16, 0.020, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat_d)

    bm.to_mesh(mesh)
    bm.free()

    obj.data.materials.append(mats["bronze"])
    obj.data.materials.append(rune_mat)

    for poly in obj.data.polygons:
        if poly.center.z > 0.002:
            poly.material_index = 1
        else:
            poly.material_index = 0

    obj.location = (ox, 0.0, z_pos)
    return obj


# ==========================================
# 4. XÂY DỰNG BỆ CẮM 1 Ô (DesertSocketPlate_1Cell)
# ==========================================
col_1cell = bpy.data.collections.new("DesertSocketPlate_1Cell")
scene.collection.children.link(col_1cell)

def build_socket_1cell(ox=-2.0, active=False):
    rune_mat = mats["rune"] if active else mats["dormant"]

    # 1. Kết cấu bệ âm sàn có thành gờ bao quanh
    add_socket_structure(col_1cell, "Struct_1C", ox)

    # 2. 4 cữ đồng cổ ở 4 góc trong
    add_socket_corner_guides(col_1cell, "Guide_1C", ox, 1.01, 0.065)

    # 3. 1 vòng mạch cổ tự vuông (tượng trưng cho khối 1 ô): bán kính 0.72m, rộng 0.06m
    add_runic_square_ring(col_1cell, "Rune_Outer_1C", ox, 0.72, 0.06, 0.058, rune_mat)

    # 4 tia dẫn mạch năng lượng chữ thập nối từ rãnh vuông vào tâm và ra viền
    add_beveled_box(col_1cell, "Ray_N_1C", (0.05, 0.42, 0.008), (ox, 0.50, 0.058), rune_mat, 0.002)
    add_beveled_box(col_1cell, "Ray_S_1C", (0.05, 0.42, 0.008), (ox, -0.50, 0.058), rune_mat, 0.002)
    add_beveled_box(col_1cell, "Ray_E_1C", (0.42, 0.05, 0.008), (ox + 0.50, 0.0, 0.058), rune_mat, 0.002)
    add_beveled_box(col_1cell, "Ray_W_1C", (0.42, 0.05, 0.008), (ox - 0.50, 0.0, 0.058), rune_mat, 0.002)

    # 4. Huy hiệu Mặt trời Sa mạc trung tâm
    add_central_sun_socket(col_1cell, "Sun_Socket_1C", ox, 0.060, rune_mat)


# ==========================================
# 5. XÂY DỰNG BỆ CẮM 2 Ô (DesertSocketPlate_2Cell)
# ==========================================
col_2cell = bpy.data.collections.new("DesertSocketPlate_2Cell")
scene.collection.children.link(col_2cell)

def build_socket_2cell(ox=2.0, active=True):
    rune_mat = mats["rune"] if active else mats["dormant"]
    gold_mat = mats["gold"] if active else mats["dormant"]

    # 1. Kết cấu bệ âm sàn
    add_socket_structure(col_2cell, "Struct_2C", ox)

    # 2. 4 cữ đồng cổ ở 4 góc trong
    add_socket_corner_guides(col_2cell, "Guide_2C", ox, 1.01, 0.065)

    # 3. Hai vòng mạch cổ tự đồng tâm (biểu thị khối 2 ô):
    # Vòng ngoài: Ngọc lam (bán kính 0.80m, rộng 0.055m)
    add_runic_square_ring(col_2cell, "Rune_Outer_2C", ox, 0.80, 0.055, 0.058, rune_mat)
    # Vòng trong: Hoàng kim hổ phách (bán kính 0.50m, rộng 0.045m)
    add_runic_square_ring(col_2cell, "Rune_Inner_2C", ox, 0.50, 0.045, 0.059, gold_mat)

    # 4 tia dẫn mạch năng lượng chữ thập
    add_beveled_box(col_2cell, "Ray_N_2C", (0.045, 0.50, 0.008), (ox, 0.55, 0.059), rune_mat, 0.002)
    add_beveled_box(col_2cell, "Ray_S_2C", (0.045, 0.50, 0.008), (ox, -0.55, 0.059), rune_mat, 0.002)
    add_beveled_box(col_2cell, "Ray_E_2C", (0.50, 0.045, 0.008), (ox + 0.55, 0.0, 0.059), rune_mat, 0.002)
    add_beveled_box(col_2cell, "Ray_W_2C", (0.50, 0.045, 0.008), (ox - 0.55, 0.0, 0.059), rune_mat, 0.002)

    # 4. Huy hiệu Mặt trời Sa mạc trung tâm
    add_central_sun_socket(col_2cell, "Sun_Socket_2C", ox, 0.060, rune_mat)


# Xây dựng cả 2 bệ (Bệ 1 ô trạng thái dormant, Bệ 2 ô trạng thái active rực sáng)
build_socket_1cell(-2.0, active=False)
build_socket_2cell(2.0, active=True)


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

# Đèn Mặt trời sa mạc (Sun Key Light): Góc xiên đổ bóng ấm áp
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
cam_data.lens = 45.0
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
output_blend = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_socket_plate.blend"
output_renders_dir = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\renders"
os.makedirs(output_renders_dir, exist_ok=True)

# Lưu .blend
bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print(f"[OK] Saved .blend to: {output_blend}")

# 1. Render Toàn cảnh (Overview Perspective): Góc nhìn 3/4 từ trên xuống thấy rõ cả 2 bệ cắm
setup_camera(cam_obj, (0.0, -6.5, 4.8), (0.0, 0.0, 0.06))
scene.render.filepath = os.path.join(output_renders_dir, "socket_render_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered overview to {scene.render.filepath}")

# 2. Render Cận cảnh Bệ 1 ô (1-Cell Closeup - Trạng thái Chờ / Dormant)
setup_camera(cam_obj, (-2.0 - 1.8, -2.4, 2.0), (-2.0, 0.0, 0.06))
scene.render.filepath = os.path.join(output_renders_dir, "socket_render_1cell_dormant.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered 1-cell dormant closeup to {scene.render.filepath}")

# 3. Render Cận cảnh Bệ 2 ô (2-Cell Closeup - Trạng thái Active 2 vòng ngọc lam & hoàng kim)
setup_camera(cam_obj, (2.0 - 1.8, -2.4, 2.0), (2.0, 0.0, 0.06))
scene.render.filepath = os.path.join(output_renders_dir, "socket_render_2cell_active.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered 2-cell active closeup to {scene.render.filepath}")

print("[SOCKET PLATES BUILD & RENDER COMPLETE]")
