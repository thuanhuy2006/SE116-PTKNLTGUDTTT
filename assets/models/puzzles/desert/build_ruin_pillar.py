"""
Script xây dựng mô hình 3D hoàn thiện cho DesertRuinPillar (Trụ cổng đá tảng sa thạch tự nhiên xếp chồng) bằng Blender 5.2.
Phong cách: Các tảng đá cự thạch sa thạch tự nhiên xếp tầng (Stacked Megalithic Sandstone Boulders),
thon dần lên đỉnh, cạnh vát phong hóa sâu tự nhiên, có rãnh hèm trượt ray đứng (Gate Guide Track Slot)
ở mặt bên để kẹp giữ và dẫn hướng phiến đá cổng di chuyển.
Kích thước chuẩn: Rộng 1.34m, Sâu 1.34m, Cao 4.25m. Gốc tọa độ tại đáy chân trụ (Z = 0).
Đồng thời render phối cảnh tổ hợp chuẩn xác (Trụ Trái X=-2.55m, Phiến Cổng X=0, Trụ Phải X=+2.55m).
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
# 2. VẬT LIỆU PBR SA THẠCH SA MẠC
# ==========================================
TEX_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\textures"

def create_materials():
    materials = {}

    tex_main_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_main.png"))
    tex_dark_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_dark.png"))
    tex_sand_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_dune_sand.png"))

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
def add_beveled_box(collection, name, size, location, material, bevel_width=0.06, bevel_segments=2, rot_z=0.0):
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
    if rot_z != 0.0:
        obj.rotation_euler.z = rot_z
    obj.data.materials.append(material)
    return obj


# ==========================================
# 4. XÂY DỰNG MÔ HÌNH TRỤ CỔNG ĐÁ TẢNG XẾP CHỒNG
# ==========================================
col_pillar = bpy.data.collections.new("DesertRuinPillar")
scene.collection.children.link(col_pillar)

def build_desert_ruin_pillar(collection, prefix="GatePillar", offset=(0, 0, 0), slot_dir=1):
    """
    Xây dựng trụ cổng bằng các tảng đá sa thạch tự nhiên xếp chồng:
    - 4 tảng đá cự thạch lớn xếp tầng (Z = 0.0 -> 3.75m), thon dần tự nhiên.
    - Đỉnh trụ giật cấp đền cổ phế tích (Z = 3.75 -> 4.25m).
    - Rãnh hèm trượt ray đứng (Gate Guide Track Slot) ở mặt bên (slot_dir = +1 -> mặt +X, -1 -> mặt -X)
      đón vừa khít ray trượt của phiến đá cổng.
    - Cạnh đá vát sâu tự nhiên (0.08m - 0.10m), các khe nối tự nhiên không dùng mâm nhô giả tạo.
    """
    ox, oy, oz = offset

    # 1. Tầng 1: Tảng đá cự thạch chân đế (Z = 0.0 -> 1.05m)
    add_beveled_box(collection, f"{prefix}_Tier1_Base", (1.36, 1.36, 1.05), (ox, oy, oz + 0.525), mats["main"], 0.09, 3, rot_z=math.radians(1.2))

    # 2. Tầng 2: Tảng đá cự thạch thứ hai (Z = 1.05 -> 2.05m)
    add_beveled_box(collection, f"{prefix}_Tier2_Megalith", (1.28, 1.28, 1.00), (ox - 0.01, oy + 0.015, oz + 1.55), mats["main"], 0.08, 3, rot_z=math.radians(-1.8))

    # 3. Tầng 3: Tảng đá cự thạch thứ ba (Z = 2.05 -> 3.00m)
    add_beveled_box(collection, f"{prefix}_Tier3_Megalith", (1.22, 1.22, 0.95), (ox + 0.01, oy - 0.01, oz + 2.525), mats["main"], 0.08, 3, rot_z=math.radians(2.0))

    # 4. Tầng 4: Tảng đá cự thạch thứ tư (Z = 3.00 -> 3.80m)
    add_beveled_box(collection, f"{prefix}_Tier4_Megalith", (1.16, 1.16, 0.80), (ox, oy, oz + 3.40), mats["main"], 0.07, 3, rot_z=math.radians(-1.0))

    # 5. Tầng 5: Đỉnh trụ phế tích giật cấp (Z = 3.80 -> 4.25m)
    add_beveled_box(collection, f"{prefix}_Tier5_Crown", (1.24, 1.24, 0.32), (ox, oy, oz + 3.96), mats["main"], 0.08, 3, rot_z=math.radians(0.8))
    # Chóp đá đỉnh vát kim tự tháp thấp
    add_beveled_box(collection, f"{prefix}_Tier5_Peak", (0.85, 0.85, 0.16), (ox, oy, oz + 4.18), mats["dark"], 0.05, 2)

    # -------------------------------------------------------------
    # RÃNH HÈM DẪN HƯỚNG TRƯỢT CỔNG (VERTICAL GUIDE TRACK SLOT)
    # -------------------------------------------------------------
    slot_x = ox + slot_dir * (0.64 - 0.08)
    add_beveled_box(collection, f"{prefix}_GuideSlot_Bed", (0.16, 0.34, 3.80), (slot_x, oy, oz + 1.95), mats["dark"], 0.02)
    add_beveled_box(collection, f"{prefix}_GuideSlot_Lip_F", (0.10, 0.10, 3.80), (slot_x, oy - 0.22, oz + 1.95), mats["main"], 0.03)
    add_beveled_box(collection, f"{prefix}_GuideSlot_Lip_B", (0.10, 0.10, 3.80), (slot_x, oy + 0.22, oz + 1.95), mats["main"], 0.03)

    # -------------------------------------------------------------
    # ĐỤN CÁT SA MẠC TÍCH TỤ CHÂN ĐẾ (DUNE SAND ACCUMULATION)
    # -------------------------------------------------------------
    add_beveled_box(collection, f"{prefix}_SandDrift_F", (1.50, 0.40, 0.24), (ox, oy - 0.68, oz + 0.12), mats["sand"], 0.06)
    add_beveled_box(collection, f"{prefix}_SandDrift_B", (1.45, 0.40, 0.20), (ox, oy + 0.68, oz + 0.10), mats["sand"], 0.05)
    add_beveled_box(collection, f"{prefix}_SandDrift_Out", (0.42, 1.45, 0.22), (ox - slot_dir * 0.68, oy, oz + 0.11), mats["sand"], 0.05)

# Dựng trụ chính
build_desert_ruin_pillar(col_pillar, prefix="GatePillar", offset=(0, 0, 0), slot_dir=1)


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
cam.lens = 32.0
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
output_blend = os.path.join(output_dir, "desert_ruin_pillar.blend")

# 1. Render Toàn cảnh Trụ cổng nhìn trọn vẹn từ chân lên đỉnh (Full Pillar Overview):
setup_camera(cam_obj, (-6.5, -7.5, 3.4), (0.0, 0.0, 2.1))
scene.render.filepath = os.path.join(output_renders_dir, "ruin_pillar_render_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered overview to {scene.render.filepath}")

# 2. Render Cận cảnh Rãnh hèm trượt ray cổng (Guide Track Closeup):
setup_camera(cam_obj, (3.2, -3.2, 2.4), (0.4, 0.0, 2.0))
scene.render.filepath = os.path.join(output_renders_dir, "ruin_pillar_render_slot_closeup.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered slot closeup to {scene.render.filepath}")

# 3. Render Phối cảnh Tổ hợp Trọn bộ Cổng (Trụ Trái X=-2.55, Cánh Cổng Phiến Đá X=0, Trụ Phải X=+2.55):
col_assembly = bpy.data.collections.new("TempGateAssembly")
scene.collection.children.link(col_assembly)

# Trụ bên trái (slot hướng sang phải +X)
build_desert_ruin_pillar(col_assembly, prefix="PillarL", offset=(-2.55, 0, 0), slot_dir=1)
# Trụ bên phải (slot hướng sang trái -X)
build_desert_ruin_pillar(col_assembly, prefix="PillarR", offset=(2.55, 0, 0), slot_dir=-1)
# Phiến đá cổng ở giữa (kích thước chuẩn 4.10m x 0.70m x 3.80m)
add_beveled_box(col_assembly, "Assembly_GateSlab_Mid", (4.10, 0.68, 3.75), (0.0, 0.0, 1.875), mats["main"], 0.06, 3)
add_beveled_box(col_assembly, "Assembly_GateSlab_Rail_L", (0.22, 0.44, 3.65), (-2.00, 0.0, 1.825), mats["dark"], 0.04)
add_beveled_box(col_assembly, "Assembly_GateSlab_Rail_R", (0.22, 0.44, 3.65), (2.00, 0.0, 1.825), mats["dark"], 0.04)

# Ẩn trụ đơn gốc trong collection chính để chụp tổ hợp
for obj in col_pillar.objects:
    obj.hide_render = True

# Đặt camera chụp toàn bộ cụm cổng (Rộng khoảng 6.5m)
setup_camera(cam_obj, (0.0, -9.8, 3.8), (0.0, 0.0, 2.1))
scene.render.filepath = os.path.join(output_renders_dir, "ruin_gate_assembly_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered assembly overview to {scene.render.filepath}")

# Khôi phục và xóa collection tạm thời
for obj in col_pillar.objects:
    obj.hide_render = False

for obj in list(col_assembly.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
bpy.data.collections.remove(col_assembly)

bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print(f"[OK] Saved .blend to: {output_blend}")
print("[DESERT RUIN PILLAR BUILD & RENDER COMPLETE]")
