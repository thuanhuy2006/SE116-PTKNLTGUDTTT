"""
Script Blender 5.2 - Dựng Model DesertExtinguishedCampfire (Lửa Trại Tàn Du Mục Sa Mạc V2).
Bao gồm:
1. Vòng đá sa thạch (10 viên đá sa mạc góc cạnh tự nhiên, màu cam đất phong hóa).
2. Lớp tro tàn đen xám loang ở đáy hố.
3. Củi than hóa (5 khúc củi xếp chéo nhau trong lòng bếp, cháy xém đen loang tro).
4. Giá 3 chân (Tripod) bằng 3 cành gỗ sa mạc vắt chéo đỉnh chóp (H = 1.68m), quấn dây thừng.
5. Xích sắt và nồi gang cổ (Cauldron / Cooking Pot) treo lơ lửng trên than tàn.
6. Camera bao quát trọn vẹn đỉnh giá 3 chân và đáy bếp.
"""

import bpy
import bmesh
import math
import os
import random
from mathutils import Vector, Euler, Matrix

# Khởi tạo scene trắng
bpy.ops.wm.read_factory_settings(use_empty=True)

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 18
scene.cycles.use_denoising = True
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.film_transparent = False

world = bpy.data.worlds.new("CampfireWorld")
scene.world = world
world.use_nodes = True
bg_node = world.node_tree.nodes.get("Background")
if bg_node:
    bg_node.inputs["Color"].default_value = (0.12, 0.10, 0.08, 1.0)
    bg_node.inputs["Strength"].default_value = 0.90

TEX_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\textures"

def create_materials():
    materials = {}

    # 1. Gỗ sa mạc (Tripod legs)
    mat_wood = bpy.data.materials.new(name="Mat_Desert_Wood")
    mat_wood.use_nodes = True
    bsdf_w = mat_wood.node_tree.nodes.get("Principled BSDF")
    bsdf_w.inputs["Base Color"].default_value = (0.38, 0.26, 0.18, 1.0)
    bsdf_w.inputs["Roughness"].default_value = 0.85
    tex_w_path = os.path.join(TEX_DIR, "tex_desert_wood.png")
    if os.path.exists(tex_w_path):
        tex_w = bpy.data.images.load(filepath=tex_w_path)
        tn_w = mat_wood.node_tree.nodes.new('ShaderNodeTexImage')
        tn_w.image = tex_w
        mat_wood.node_tree.links.new(tn_w.outputs['Color'], bsdf_w.inputs['Base Color'])
    materials["wood"] = mat_wood

    # 2. Củi cháy than hóa & Tro tàn (Charred Wood & Ashes)
    mat_char = bpy.data.materials.new(name="Mat_Charred_Wood")
    mat_char.use_nodes = True
    bsdf_c = mat_char.node_tree.nodes.get("Principled BSDF")
    bsdf_c.inputs["Base Color"].default_value = (0.12, 0.11, 0.11, 1.0)
    bsdf_c.inputs["Roughness"].default_value = 0.95
    tex_c_path = os.path.join(TEX_DIR, "tex_charred_wood.png")
    if os.path.exists(tex_c_path):
        tex_c = bpy.data.images.load(filepath=tex_c_path)
        tn_c = mat_char.node_tree.nodes.new('ShaderNodeTexImage')
        tn_c.image = tex_c
        mat_char.node_tree.links.new(tn_c.outputs['Color'], bsdf_c.inputs['Base Color'])
    materials["charred"] = mat_char

    # 3. Đá sa thạch quây bếp (Sandstone Ring - màu cam đất sa thạc phong hóa)
    mat_stone = bpy.data.materials.new(name="Mat_Campfire_Stone")
    mat_stone.use_nodes = True
    bsdf_st = mat_stone.node_tree.nodes.get("Principled BSDF")
    bsdf_st.inputs["Base Color"].default_value = (0.58, 0.40, 0.28, 1.0) # Cam đất sẫm
    bsdf_st.inputs["Roughness"].default_value = 0.94
    materials["stone"] = mat_stone

    # 4. Nồi gang cổ & Xích sắt (Cast Iron Pot & Chain)
    mat_iron = bpy.data.materials.new(name="Mat_Cast_Iron")
    mat_iron.use_nodes = True
    bsdf_i = mat_iron.node_tree.nodes.get("Principled BSDF")
    bsdf_i.inputs["Base Color"].default_value = (0.20, 0.19, 0.18, 1.0)
    bsdf_i.inputs["Metallic"].default_value = 0.70
    bsdf_i.inputs["Roughness"].default_value = 0.60
    tex_i_path = os.path.join(TEX_DIR, "tex_cast_iron.png")
    if os.path.exists(tex_i_path):
        tex_i = bpy.data.images.load(filepath=tex_i_path)
        tn_i = mat_iron.node_tree.nodes.new('ShaderNodeTexImage')
        tn_i.image = tex_i
        mat_iron.node_tree.links.new(tn_i.outputs['Color'], bsdf_i.inputs['Base Color'])
    materials["iron"] = mat_iron

    # 5. Dây thừng buộc (Rope)
    mat_rope = bpy.data.materials.new(name="Mat_Camp_Rope")
    mat_rope.use_nodes = True
    bsdf_r = mat_rope.node_tree.nodes.get("Principled BSDF")
    bsdf_r.inputs["Base Color"].default_value = (0.72, 0.62, 0.46, 1.0)
    bsdf_r.inputs["Roughness"].default_value = 0.96
    materials["rope"] = mat_rope

    return materials

mats = create_materials()

# Thiết lập ánh sáng Studio sa mạc
def setup_lighting():
    sun_data = bpy.data.lights.new(name="SunDesert", type='SUN')
    sun_data.energy = 3.8
    sun_data.color = (1.0, 0.94, 0.85)
    sun_data.angle = math.radians(5.0)
    sun_obj = bpy.data.objects.new(name="SunDesert", object_data=sun_data)
    bpy.context.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = Euler((math.radians(50), math.radians(25), math.radians(-45)), 'XYZ')

    fill_data = bpy.data.lights.new(name="SkyFill", type='SUN')
    fill_data.energy = 1.2
    fill_data.color = (0.75, 0.85, 0.98)
    fill_obj = bpy.data.objects.new(name="SkyFill", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = Euler((math.radians(-65), 0, math.radians(135)), 'XYZ')

    bounce_data = bpy.data.lights.new(name="GroundBounce", type='SUN')
    bounce_data.energy = 0.6
    bounce_data.color = (0.95, 0.78, 0.52)
    bounce_obj = bpy.data.objects.new(name="GroundBounce", object_data=bounce_data)
    bpy.context.collection.objects.link(bounce_obj)
    bounce_obj.rotation_euler = Euler((math.radians(120), 0, math.radians(30)), 'XYZ')

    # Nền cát sa mạc
    bpy.ops.mesh.primitive_plane_add(size=25, location=(0, 0, 0))
    sand = bpy.context.active_object
    sand.name = "SandGround"
    mat_sand = bpy.data.materials.new(name="Mat_Sand")
    mat_sand.use_nodes = True
    bsdf_s = mat_sand.node_tree.nodes.get("Principled BSDF")
    bsdf_s.inputs["Base Color"].default_value = (0.86, 0.72, 0.48, 1.0)
    bsdf_s.inputs["Roughness"].default_value = 0.96
    sand.data.materials.append(mat_sand)

setup_lighting()

# =========================================================================
# THIẾT KẾ ĐẠO CỤ LỬA TRẠI TÀN (DESERT EXTINGUISHED CAMPFIRE V2)
# =========================================================================

# 1. HỐ TRO TÀN (ASH BED)
print("-> Đang dựng Hố tro tàn...", flush=True)
bm_ash = bmesh.new()
N_ASH = 24
ash_center = bm_ash.verts.new(Vector((0, 0, 0.02)))
ash_rim = []
random.seed(42)
for i in range(N_ASH):
    angle = i * 2.0 * math.pi / N_ASH
    r = 0.85 + 0.08 * math.sin(angle * 3.0) + random.uniform(-0.04, 0.04)
    vx = r * math.cos(angle)
    vy = r * math.sin(angle)
    ash_rim.append(bm_ash.verts.new(Vector((vx, vy, 0.005))))

for i in range(N_ASH):
    v1 = ash_rim[i]
    v2 = ash_rim[(i + 1) % N_ASH]
    bm_ash.faces.new((ash_center, v1, v2))

bm_ash.normal_update()
mesh_ash = bpy.data.meshes.new("Mesh_Campfire_Ash")
bm_ash.to_mesh(mesh_ash)
bm_ash.free()
obj_ash = bpy.data.objects.new("Campfire_AshBed", mesh_ash)
bpy.context.collection.objects.link(obj_ash)
obj_ash.data.materials.append(mats["charred"])

# 2. VÒNG ĐÁ SA THẠCH (SANDSTONE RING - 10 viên đá sa mạc góc cạnh)
print("-> Đang dựng Vòng đá sa thạch góc cạnh...", flush=True)
NUM_STONES = 10
stone_radius = 0.88
random.seed(123)

for i in range(NUM_STONES):
    angle = i * (2.0 * math.pi / NUM_STONES) + random.uniform(-0.08, 0.08)
    dist = stone_radius + random.uniform(-0.04, 0.05)
    sx = dist * math.cos(angle)
    sy = dist * math.sin(angle)
    sz = 0.10 + random.uniform(0.0, 0.03)

    rx = random.uniform(0.18, 0.24)
    ry = random.uniform(0.14, 0.19)
    rz = random.uniform(0.11, 0.16)

    # Dùng Icosphere 2 cấp để tạo mặt đá góc cạnh tự nhiên
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=2,
        radius=1.0,
        location=(sx, sy, sz)
    )
    stone = bpy.context.active_object
    stone.name = f"Campfire_Stone_{i+1}"
    stone.scale = (rx, ry, rz)
    stone.rotation_euler = Euler((
        random.uniform(-0.35, 0.35),
        random.uniform(-0.35, 0.35),
        angle + math.radians(90)
    ), 'XYZ')
    
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    stone.data.materials.append(mats["stone"])
    # Flat shading để giữ mặt cắt đá sa thạch góc cạnh
    for p in stone.data.polygons:
        p.use_smooth = False

# 3. KHÚC CỦI CHÁY THAN HÓA (CHARRED LOGS)
print("-> Đang dựng Củi than hóa...", flush=True)
log_configs = [
    (0.05, -0.05, 0.07, 10, -15, 35, 0.85, 0.07),
    (-0.10, 0.12, 0.09, -12, 18, -40, 0.78, 0.065),
    (0.15, 0.10, 0.12, 18, 12, 110, 0.72, 0.06),
    (-0.15, -0.12, 0.14, -8, -14, 80, 0.68, 0.055),
    (0.0, 0.0, 0.18, 0, 5, -15, 0.60, 0.05),
]

for i, (lx, ly, lz, rx, ry, rz, length, radius) in enumerate(log_configs):
    bpy.ops.mesh.primitive_cylinder_add(
        radius=radius,
        depth=length,
        location=(lx, ly, lz),
        vertices=10
    )
    log_obj = bpy.context.active_object
    log_obj.name = f"Campfire_Log_{i+1}"
    log_obj.rotation_euler = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), 'XYZ')
    log_obj.data.materials.append(mats["charred"])
    for p in log_obj.data.polygons:
        p.use_smooth = True

# 4. GIÁ 3 CHÂN GỖ SA MẠC (TRIPOD)
print("-> Đang dựng Giá 3 chân Tripod sa mạc...", flush=True)
H_APEX = 1.68
R_BASE = 1.12
tripod_angles = [0.0, 2.0 * math.pi / 3.0, 4.0 * math.pi / 3.0]

for i, base_ang in enumerate(tripod_angles):
    bx = R_BASE * math.cos(base_ang)
    by = R_BASE * math.sin(base_ang)
    bz = 0.0

    cross_ang = base_ang + math.pi + 0.16 * (i - 1)
    tx = 0.13 * math.cos(cross_ang)
    ty = 0.13 * math.sin(cross_ang)
    tz = H_APEX + 0.18

    leg_vec = Vector((tx - bx, ty - by, tz - bz))
    leg_len = leg_vec.length
    leg_mid = Vector((bx, by, bz)) + leg_vec * 0.5

    bpy.ops.mesh.primitive_cylinder_add(
        radius=0.045,
        depth=leg_len,
        location=leg_mid,
        vertices=10
    )
    leg = bpy.context.active_object
    leg.name = f"Campfire_TripodLeg_{i+1}"
    
    rot_quat = Vector((0, 0, 1)).rotation_difference(leg_vec.normalized())
    leg.rotation_euler = rot_quat.to_euler()
    leg.data.materials.append(mats["wood"])
    for p in leg.data.polygons:
        p.use_smooth = True

# Dây thừng quấn quanh khớp nối đỉnh Tripod
bpy.ops.mesh.primitive_torus_add(
    major_radius=0.095,
    minor_radius=0.025,
    location=(0, 0, H_APEX - 0.02),
    major_segments=14,
    minor_segments=8
)
tripod_rope = bpy.context.active_object
tripod_rope.name = "Campfire_TripodRope"
tripod_rope.data.materials.append(mats["rope"])

# 5. XÍCH SẮT TREO NỒI (IRON CHAIN)
print("-> Đang dựng Xích sắt treo...", flush=True)
bpy.ops.mesh.primitive_cylinder_add(
    radius=0.012,
    depth=0.74,
    location=(0, 0, 1.25),
    vertices=8
)
chain = bpy.context.active_object
chain.name = "Campfire_IronChain"
chain.data.materials.append(mats["iron"])

# 6. NỒI GANG CỔ SA MẠC (CAST IRON CAULDRON / POT)
print("-> Đang dựng Nồi gang cổ...", flush=True)
bpy.ops.mesh.primitive_uv_sphere_add(
    radius=0.32,
    location=(0, 0, 0.62),
    segments=18,
    ring_count=12
)
pot_belly = bpy.context.active_object
pot_belly.name = "Campfire_PotBelly"
pot_belly.scale = (1.0, 1.0, 0.85)
bpy.ops.object.transform_apply(scale=True)
pot_belly.data.materials.append(mats["iron"])
for p in pot_belly.data.polygons:
    p.use_smooth = True

# Cổ nồi & Vành miệng (Rim)
bpy.ops.mesh.primitive_cylinder_add(
    radius=0.25,
    depth=0.10,
    location=(0, 0, 0.85),
    vertices=18
)
pot_rim = bpy.context.active_object
pot_rim.name = "Campfire_PotRim"
pot_rim.data.materials.append(mats["iron"])
for p in pot_rim.data.polygons:
    p.use_smooth = True

# Vành mép loe (Flanged lip)
bpy.ops.mesh.primitive_torus_add(
    major_radius=0.26,
    minor_radius=0.025,
    location=(0, 0, 0.90),
    major_segments=18,
    minor_segments=8
)
pot_lip = bpy.context.active_object
pot_lip.name = "Campfire_PotLip"
pot_lip.data.materials.append(mats["iron"])
for p in pot_lip.data.polygons:
    p.use_smooth = True

# Quai treo cong hình bán nguyệt (Wire Handle / Bail)
bpy.ops.mesh.primitive_torus_add(
    major_radius=0.27,
    minor_radius=0.012,
    location=(0, 0, 0.88),
    major_segments=18,
    minor_segments=6
)
pot_handle = bpy.context.active_object
pot_handle.name = "Campfire_PotHandle"
pot_handle.rotation_euler = Euler((math.radians(90), 0, 0), 'XYZ')
pot_handle.scale = (1.0, 0.8, 1.0)
bpy.ops.object.transform_apply(scale=True)
pot_handle.data.materials.append(mats["iron"])
for p in pot_handle.data.polygons:
    p.use_smooth = True

# =========================================================================
# SETUP CAMERA VÀ RENDER 3 GÓC XEM TRƯỚC
# =========================================================================
RENDER_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\renders"
os.makedirs(RENDER_DIR, exist_ok=True)

cam_data = bpy.data.cameras.new("CampfireCamera")
cam_data.lens = 45
cam_obj = bpy.data.objects.new("CampfireCamera", cam_data)
bpy.context.collection.objects.link(cam_obj)
scene.camera = cam_obj

# Camera 1: Phối cảnh 3/4 Toàn cảnh (Bao quát trọn vẹn từ đỉnh tripod 1.85m xuống đá sát đất)
cam_obj.location = Vector((-3.4, -3.8, 2.6))
look_target = Vector((0.0, 0.0, 0.95))
dir_cam = (look_target - cam_obj.location).normalized()
cam_obj.rotation_euler = dir_cam.to_track_quat('-Z', 'Y').to_euler()

scene.render.filepath = os.path.join(RENDER_DIR, "campfire_overview.png")
print("[RENDER 1/3] Đang render campfire_overview.png...", flush=True)
bpy.ops.render.render(write_still=True)

# Camera 2: Cận cảnh Nồi gang, xích sắt và than củi bốc tro
cam_data.lens = 65
cam_obj.location = Vector((-1.8, -2.0, 1.3))
look_pot = Vector((0.0, 0.0, 0.65))
dir_cam = (look_pot - cam_obj.location).normalized()
cam_obj.rotation_euler = dir_cam.to_track_quat('-Z', 'Y').to_euler()

scene.render.filepath = os.path.join(RENDER_DIR, "campfire_closeup.png")
print("[RENDER 2/3] Đang render campfire_closeup.png...", flush=True)
bpy.ops.render.render(write_still=True)

# Camera 3: Tầm mắt sa mạc thấp nhìn ngang
cam_data.lens = 45
cam_obj.location = Vector((2.8, -3.0, 1.3))
look_eye = Vector((0.0, 0.0, 0.85))
dir_cam = (look_eye - cam_obj.location).normalized()
cam_obj.rotation_euler = dir_cam.to_track_quat('-Z', 'Y').to_euler()

scene.render.filepath = os.path.join(RENDER_DIR, "campfire_eye_level.png")
print("[RENDER 3/3] Đang render campfire_eye_level.png...", flush=True)
bpy.ops.render.render(write_still=True)

blend_path = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\desert_campfire.blend"
bpy.ops.wm.save_as_mainfile(filepath=blend_path)
print(f"[OK] Đã lưu file .blend tại {blend_path}", flush=True)
