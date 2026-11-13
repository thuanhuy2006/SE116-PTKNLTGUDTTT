"""
Script xây dựng mô hình 3D cho DesertRuinGate (Phiến đá cổ di chuyển / nâng hạ) bằng Blender 5.2.
Phong cách theo yêu cầu người dùng:
- Lược bỏ toàn bộ chi tiết huy hiệu mặt trời và khung đồng gia cố.
- Tạo hình chuẩn 1 phiến đá sa thạch nguyên khối cự thạch có thể di chuyển / trượt lên xuống (Movable Megalith Stone Slab).
- Kiến trúc cự thạch 3 tầng đá xếp lớp tự nhiên (Megalithic Stone Courses), gờ tiếp giáp vát sâu,
  không dán khung giả tạo, bề mặt đá sa thạch vàng ấm có vân thớ địa tầng.
- Hai bên mép biên có gờ ngàm trượt dẫn hướng (Sliding Guide Tongues) chạy dọc thân đá.
- Đỉnh đá giật cấp phế tích nứt mẻ tự nhiên, chân đế có đụn cát sa mạc thoai thoải.
Kích thước chuẩn: Rộng 4.10m, Cao 3.80m, Dày 0.72m. Gốc tọa độ tại đáy chân phiến đá (Z = 0).
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler, Matrix

# ==========================================
# 1. KHỞI TẠO VÀ CẤU HÌNH RENDER CYCLES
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

world = bpy.data.worlds.new("DesertWorld")
scene.world = world
world.use_nodes = True
bg_node = world.node_tree.nodes.get("Background")
if bg_node:
    bg_node.inputs["Color"].default_value = (0.07, 0.06, 0.045, 1.0)
    bg_node.inputs["Strength"].default_value = 0.6


# ==========================================
# 2. VẬT LIỆU PBR SA THẠCH SA MẠC THUẦN TÚY
# ==========================================
TEX_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\textures"

def create_materials():
    materials = {}

    tex_main_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_main.png"))
    tex_dark_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_dark.png"))
    tex_sand_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_dune_sand.png"))

    # 1. Mat_Sandstone_Main (Sa thạch thân phiến đá vàng ấm, vân thớ địa tầng)
    mat_main = bpy.data.materials.new(name="Mat_Sandstone_Main")
    mat_main.use_nodes = True
    nodes_m = mat_main.node_tree.nodes
    links_m = mat_main.node_tree.links
    bsdf_m = nodes_m.get("Principled BSDF")
    bsdf_m.inputs["Roughness"].default_value = 0.88
    bsdf_m.inputs["Metallic"].default_value = 0.0
    bsdf_m.inputs["Base Color"].default_value = (0.80, 0.62, 0.38, 1.0)
    tex_node_m = nodes_m.new('ShaderNodeTexImage')
    tex_node_m.image = tex_main_img
    links_m.new(tex_node_m.outputs['Color'], bsdf_m.inputs['Base Color'])
    materials["main"] = mat_main

    # 2. Mat_Sandstone_Dark (Sa thạch sẫm khe rãnh nứt và ngàm đá)
    mat_dark = bpy.data.materials.new(name="Mat_Sandstone_Dark")
    mat_dark.use_nodes = True
    nodes_d = mat_dark.node_tree.nodes
    links_d = mat_dark.node_tree.links
    bsdf_d = nodes_d.get("Principled BSDF")
    bsdf_d.inputs["Roughness"].default_value = 0.92
    bsdf_d.inputs["Metallic"].default_value = 0.0
    bsdf_d.inputs["Base Color"].default_value = (0.44, 0.30, 0.17, 1.0)
    tex_node_d = nodes_d.new('ShaderNodeTexImage')
    tex_node_d.image = tex_dark_img
    links_d.new(tex_node_d.outputs['Color'], bsdf_d.inputs['Base Color'])
    materials["dark"] = mat_dark

    # 3. Mat_Dune_Sand (Cát sa mạc bám chân phiến đá)
    mat_sand = bpy.data.materials.new(name="Mat_Dune_Sand")
    mat_sand.use_nodes = True
    nodes_s = mat_sand.node_tree.nodes
    links_s = mat_sand.node_tree.links
    bsdf_s = nodes_s.get("Principled BSDF")
    bsdf_s.inputs["Roughness"].default_value = 0.95
    bsdf_s.inputs["Metallic"].default_value = 0.0
    bsdf_s.inputs["Base Color"].default_value = (0.86, 0.72, 0.46, 1.0)
    tex_node_s = nodes_s.new('ShaderNodeTexImage')
    tex_node_s.image = tex_sand_img
    links_s.new(tex_node_s.outputs['Color'], bsdf_s.inputs['Base Color'])
    materials["sand"] = mat_sand

    return materials

mats = create_materials()


# ==========================================
# 3. HÀM TẠO MESH HÌNH HỌC VỚI UV MAPPING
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


# ==========================================
# 4. XÂY DỰNG MÔ HÌNH PHIẾN ĐÁ DI CHUYỂN
# ==========================================
col_gate = bpy.data.collections.new("DesertRuinGate")
scene.collection.children.link(col_gate)

def build_desert_movable_stone_slab():
    """
    Xây dựng một phiến đá cự thạch sa mạc di chuyển / nâng hạ tự nhiên:
    - Kích thước chuẩn: Rộng 4.10m, Cao 3.80m, Dày 0.72m
    - Hoàn toàn là chất liệu sa thạch sa mạc cổ đại.
    - Cấu trúc:
      1. Khối thân cự thạch gồm 3 tầng đá xếp lớp nguyên phiến (Megalithic Courses)
         với các đường nối vát cạnh (bevel seams) sâu, tự nhiên.
      2. Hai bên mép biên có gờ ngàm trượt dẫn hướng (Sliding Guide Rails) vát cạnh,
         giúp nhận diện trực quan đây là một phiến đá trượt ray theo trục đứng.
      3. Đỉnh phiến đá giật cấp phế tích nứt mẻ tự nhiên, có các tảng đá nứt chông chênh.
      4. Cát sa mạc lắng đọng ở các gờ hèm và chân phiến đá.
    """
    # -------------------------------------------------------------
    # 1. BA TẦNG ĐÁ CỰ THẠCH NGUYÊN KHỐI (MEGALITHIC COURSES)
    # -------------------------------------------------------------
    # a) Tầng dưới (Base Course): Z = 0.0 -> 1.25m
    # Khối đá sa thạch chân đế vững chãi dày 0.70m, rộng 3.80m, cao 1.25m
    add_beveled_box(col_gate, "Course_Bottom_Mid", (2.30, 0.70, 1.25), (0.0, 0.0, 0.625), mats["main"], 0.05, 3)
    add_beveled_box(col_gate, "Course_Bottom_L", (0.75, 0.68, 1.25), (-1.52, -0.01, 0.625), mats["main"], 0.05, 3)
    add_beveled_box(col_gate, "Course_Bottom_R", (0.75, 0.68, 1.25), (1.52, 0.01, 0.625), mats["main"], 0.05, 3)

    # b) Tầng giữa (Middle Course): Z = 1.25 -> 2.50m
    # Khối đá thân giữa hơi thụt vào 1.5cm tạo độ giật tầng địa tầng sa thạch tự nhiên
    add_beveled_box(col_gate, "Course_Middle_L", (1.20, 0.67, 1.25), (-1.30, 0.01, 1.875), mats["main"], 0.05, 3)
    add_beveled_box(col_gate, "Course_Middle_Mid", (1.40, 0.68, 1.25), (0.0, -0.01, 1.875), mats["main"], 0.05, 3)
    add_beveled_box(col_gate, "Course_Middle_R", (1.20, 0.67, 1.25), (1.30, 0.00, 1.875), mats["main"], 0.05, 3)

    # c) Tầng đỉnh (Top Course): Z = 2.50 -> 3.80m
    # Đỉnh phế tích giật cấp không đối xứng
    # Khối giữa đỉnh cao nhất (cao tới 3.80m)
    add_beveled_box(col_gate, "Course_Top_Mid", (2.10, 0.68, 1.30), (0.0, 0.0, 3.15), mats["main"], 0.06, 3)
    # Cánh trái đỉnh cao 3.72m
    add_beveled_box(col_gate, "Course_Top_L", (0.85, 0.65, 1.22), (-1.47, -0.01, 3.11), mats["main"], 0.06, 3)
    # Cánh phải đỉnh bị nứt vỡ sạt lở (thấp hơn: cao 3.48m)
    add_beveled_box(col_gate, "Course_Top_R_Broken", (0.85, 0.65, 0.98), (1.47, 0.01, 2.99), mats["main"], 0.06, 3)
    # Khối đá vỡ nứt chông chênh rời rạc trên mép cánh phải
    add_beveled_box(col_gate, "Course_Top_R_Loose_Stone", (0.45, 0.52, 0.22), (1.55, 0.02, 3.60), mats["dark"], 0.04, 2)

    # -------------------------------------------------------------
    # 2. HAI GỜ NGÀM TRƯỢT RAY DẪN HƯỚNG 2 BÊN (SLIDING GUIDE TONGUES)
    # -------------------------------------------------------------
    # Nhô ra ở X = ±1.96m, đóng vai trò then/ray trượt dọc hai bên cột cổng
    add_beveled_box(col_gate, "Sliding_Rail_Tongue_L", (0.22, 0.44, 3.65), (-1.96, 0.0, 1.825), mats["dark"], 0.04, 2)
    add_beveled_box(col_gate, "Sliding_Rail_Tongue_R", (0.22, 0.44, 3.45), (1.96, 0.0, 1.725), mats["dark"], 0.04, 2)

    # -------------------------------------------------------------
    # 3. KHE VỮA & RÃNH TIẾP GIÁP KHỐI ĐÁ TỰ NHIÊN (MORTAR JOINTS)
    # -------------------------------------------------------------
    # Rãnh ngang phân tách tầng dưới - giữa (Z = 1.25m) và tầng giữa - đỉnh (Z = 2.50m)
    add_beveled_box(col_gate, "Joint_Horiz_1", (3.82, 0.72, 0.04), (0.0, 0.0, 1.25), mats["dark"], 0.01)
    add_beveled_box(col_gate, "Joint_Horiz_2", (3.82, 0.72, 0.04), (0.0, 0.0, 2.50), mats["dark"], 0.01)

    # Rãnh dọc so le giữa các khối đá
    add_beveled_box(col_gate, "Joint_Vert_Bottom_L", (0.04, 0.72, 1.25), (-1.15, 0.0, 0.625), mats["dark"], 0.01)
    add_beveled_box(col_gate, "Joint_Vert_Bottom_R", (0.04, 0.72, 1.25), (1.15, 0.0, 0.625), mats["dark"], 0.01)
    add_beveled_box(col_gate, "Joint_Vert_Mid_L", (0.04, 0.72, 1.25), (-0.70, 0.0, 1.875), mats["dark"], 0.01)
    add_beveled_box(col_gate, "Joint_Vert_Mid_R", (0.04, 0.72, 1.25), (0.70, 0.0, 1.875), mats["dark"], 0.01)
    add_beveled_box(col_gate, "Joint_Vert_Top_L", (0.04, 0.72, 1.25), (-1.05, 0.0, 3.125), mats["dark"], 0.01)
    add_beveled_box(col_gate, "Joint_Vert_Top_R", (0.04, 0.72, 1.00), (1.05, 0.0, 3.00), mats["dark"], 0.01)

    # -------------------------------------------------------------
    # 4. CÁT SA MẠC ĐỌNG CHÂN ĐẾ (DUNE SAND ACCUMULATION)
    # -------------------------------------------------------------
    # Đụn cát vàng tích tụ tự nhiên dưới đáy chân phiến đá (Z = 0.0 -> 0.28m)
    add_beveled_box(col_gate, "Sand_Drift_F1", (1.60, 0.22, 0.25), (-1.0, -0.36, 0.125), mats["sand"], 0.05)
    add_beveled_box(col_gate, "Sand_Drift_F2", (1.40, 0.20, 0.18), (1.0, -0.35, 0.09), mats["sand"], 0.04)
    add_beveled_box(col_gate, "Sand_Drift_B1", (1.80, 0.22, 0.22), (0.0, 0.36, 0.11), mats["sand"], 0.05)

    return col_gate

build_desert_movable_stone_slab()


# ==========================================
# 5. THIẾT LẬP CAMERA, ÁNH SÁNG & RENDER
# ==========================================
lamp_sun = bpy.data.lights.new(name="DesertSun", type='SUN')
lamp_sun.color = (1.0, 0.93, 0.82)
lamp_sun.energy = 4.2
lamp_sun.angle = math.radians(5.0)
obj_sun = bpy.data.objects.new("DesertSun", lamp_sun)
scene.collection.objects.link(obj_sun)
obj_sun.rotation_euler = Euler((math.radians(50), math.radians(18), math.radians(-38)), 'XYZ')

lamp_fill = bpy.data.lights.new(name="SkyFill", type='SUN')
lamp_fill.color = (0.65, 0.78, 0.95)
lamp_fill.energy = 0.8
obj_fill = bpy.data.objects.new("SkyFill", lamp_fill)
scene.collection.objects.link(obj_fill)
obj_fill.rotation_euler = Euler((math.radians(-40), 0, math.radians(130)), 'XYZ')

cam = bpy.data.cameras.new("RenderCamera")
cam.lens = 45.0
cam_obj = bpy.data.objects.new("RenderCamera", cam)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

def setup_camera(cam_obj, eye_pos, target_pos):
    cam_obj.location = eye_pos
    direction = Vector(target_pos) - Vector(eye_pos)
    rot_quat = direction.to_track_quat('-Z', 'Y')
    cam_obj.rotation_mode = 'QUATERNION'
    cam_obj.rotation_quaternion = rot_quat


# ==========================================
# 6. RENDER 3 GÓC CHỤP & LƯU FILE
# ==========================================
output_dir = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert"
output_renders_dir = os.path.join(output_dir, "renders")
os.makedirs(output_renders_dir, exist_ok=True)
output_blend = os.path.join(output_dir, "desert_ruin_gate.blend")

# 1. Render Toàn cảnh Phối cảnh Isometric 3/4 mặt trước:
setup_camera(cam_obj, (-5.2, -6.8, 3.8), (0.0, 0.0, 1.9))
scene.render.filepath = os.path.join(output_renders_dir, "ruin_gate_render_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered overview to {scene.render.filepath}")

# 2. Render Cận cảnh Bề mặt đá, thớ vân & đường tiếp giáp cự thạch:
setup_camera(cam_obj, (0.0, -2.6, 2.00), (0.0, 0.0, 1.90))
scene.render.filepath = os.path.join(output_renders_dir, "ruin_gate_render_emblem.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered surface closeup to {scene.render.filepath}")

# 3. Render Góc nghiêng nhìn gờ ray trượt 2 bên và độ dày:
setup_camera(cam_obj, (4.2, -4.5, 3.4), (0.5, 0.0, 2.2))
scene.render.filepath = os.path.join(output_renders_dir, "ruin_gate_render_side.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered side guide rail to {scene.render.filepath}")

bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print(f"[OK] Saved .blend to: {output_blend}")
print("[DESERT MOVABLE STONE SLAB COMPLETE]")
