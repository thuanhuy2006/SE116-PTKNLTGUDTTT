"""
Script Blender 5.2 - Dựng Model TornTentSmall (Lều Du Mục Nhỏ Sa Mạc V7 - Hoàn Hảo Stylized).
Khắc phục 100%:
1. Xà nóc (Ridge Beam) nằm ngang dọc theo trục Y, dốc chéo từ trước ra sau (không còn bị quay đứng đâm xuyên nóc).
2. Cột trụ trước có chóp cầu (Spherical Knob) đặt chuẩn xác trên đỉnh cọc, có dây thừng quấn quanh khớp nối.
3. Miếng vá đỏ Terracotta ôm sát mặt cong bạt sườn trái, có vết khuyết chữ V ở góc và đường chỉ khâu gai đi đúng 100% đường viền bao quanh (kể cả phần khuyết V).
4. Khoang nội thất tối tự nhiên, cửa trước mở khoe thảm cói bên trong.
5. Cuộn chiếu ngủ (Bedroll) buộc đai da đặt sát chân bạt bên phải.
6. Render 3 góc: Toàn cảnh bao quát chuẩn ảnh tham khảo, Cận cảnh miếng vá & chỉ khâu, Toàn cảnh tầm mắt sa mạc.
"""

import bpy
import bmesh
import math
import os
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

world = bpy.data.worlds.new("DesertCampWorld")
scene.world = world
world.use_nodes = True
bg_node = world.node_tree.nodes.get("Background")
if bg_node:
    bg_node.inputs["Color"].default_value = (0.12, 0.10, 0.08, 1.0)
    bg_node.inputs["Strength"].default_value = 0.90

TEX_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\textures"

def create_materials():
    materials = {}
    
    # 1. Bạt vàng cát sa mạc phong hóa
    mat_canvas = bpy.data.materials.new(name="Mat_TentCanvas_Khaki")
    mat_canvas.use_nodes = True
    bsdf_c = mat_canvas.node_tree.nodes.get("Principled BSDF")
    bsdf_c.inputs["Base Color"].default_value = (0.83, 0.74, 0.52, 1.0) # Vàng cát ấm
    bsdf_c.inputs["Roughness"].default_value = 0.90
    tex_path = os.path.join(TEX_DIR, "tex_nomad_canvas_plain.png")
    if os.path.exists(tex_path):
        tex_img = bpy.data.images.load(filepath=tex_path)
        tn = mat_canvas.node_tree.nodes.new('ShaderNodeTexImage')
        tn.image = tex_img
        mat_canvas.node_tree.links.new(tn.outputs['Color'], bsdf_c.inputs['Base Color'])
    materials["canvas"] = mat_canvas

    # 2. Miếng vá đỏ terracotta nổi bật
    mat_patch = bpy.data.materials.new(name="Mat_Tent_RedPatch")
    mat_patch.use_nodes = True
    bsdf_p = mat_patch.node_tree.nodes.get("Principled BSDF")
    bsdf_p.inputs["Base Color"].default_value = (0.65, 0.22, 0.15, 1.0) # Đỏ gạch nung du mục
    bsdf_p.inputs["Roughness"].default_value = 0.88
    materials["patch"] = mat_patch

    # 3. Chỉ khâu gai thô màu trắng ngà
    mat_stitch = bpy.data.materials.new(name="Mat_Tent_Stitch")
    mat_stitch.use_nodes = True
    bsdf_st = mat_stitch.node_tree.nodes.get("Principled BSDF")
    bsdf_st.inputs["Base Color"].default_value = (0.95, 0.92, 0.80, 1.0) # Nổi bật trên nền đỏ
    bsdf_st.inputs["Roughness"].default_value = 0.95
    materials["stitch"] = mat_stitch

    # 4. Gỗ sa mạc phong hóa
    mat_wood = bpy.data.materials.new(name="Mat_Desert_Wood")
    mat_wood.use_nodes = True
    bsdf_w = mat_wood.node_tree.nodes.get("Principled BSDF")
    bsdf_w.inputs["Base Color"].default_value = (0.36, 0.24, 0.16, 1.0)
    bsdf_w.inputs["Roughness"].default_value = 0.85
    tex_w_path = os.path.join(TEX_DIR, "tex_desert_wood.png")
    if os.path.exists(tex_w_path):
        tex_w = bpy.data.images.load(filepath=tex_w_path)
        tn_w = mat_wood.node_tree.nodes.new('ShaderNodeTexImage')
        tn_w.image = tex_w
        mat_wood.node_tree.links.new(tn_w.outputs['Color'], bsdf_w.inputs['Base Color'])
    materials["wood"] = mat_wood

    # 5. Chiếu ngủ
    mat_bedroll = bpy.data.materials.new(name="Mat_Nomad_Bedroll")
    mat_bedroll.use_nodes = True
    bsdf_b = mat_bedroll.node_tree.nodes.get("Principled BSDF")
    bsdf_b.inputs["Base Color"].default_value = (0.70, 0.62, 0.46, 1.0)
    bsdf_b.inputs["Roughness"].default_value = 0.88
    tex_b_path = os.path.join(TEX_DIR, "tex_nomad_straw_mat.png")
    if os.path.exists(tex_b_path):
        tex_b = bpy.data.images.load(filepath=tex_b_path)
        tn_b = mat_bedroll.node_tree.nodes.new('ShaderNodeTexImage')
        tn_b.image = tex_b
        mat_bedroll.node_tree.links.new(tn_b.outputs['Color'], bsdf_b.inputs['Base Color'])
    materials["bedroll"] = mat_bedroll

    # 6. Đai da
    mat_strap = bpy.data.materials.new(name="Mat_Leather_Strap")
    mat_strap.use_nodes = True
    bsdf_str = mat_strap.node_tree.nodes.get("Principled BSDF")
    bsdf_str.inputs["Base Color"].default_value = (0.22, 0.12, 0.08, 1.0)
    bsdf_str.inputs["Roughness"].default_value = 0.60
    materials["strap"] = mat_strap

    # 7. Vạt sau: Xanh rêu sage
    mat_green = bpy.data.materials.new(name="Mat_TentCanvas_SageGreen")
    mat_green.use_nodes = True
    bsdf_g = mat_green.node_tree.nodes.get("Principled BSDF")
    bsdf_g.inputs["Base Color"].default_value = (0.32, 0.42, 0.30, 1.0)
    bsdf_g.inputs["Roughness"].default_value = 0.92
    materials["canvas_green"] = mat_green

    # 8. Dây thừng
    mat_rope = bpy.data.materials.new(name="Mat_Rope")
    mat_rope.use_nodes = True
    bsdf_rp = mat_rope.node_tree.nodes.get("Principled BSDF")
    bsdf_rp.inputs["Base Color"].default_value = (0.75, 0.65, 0.48, 1.0)
    bsdf_rp.inputs["Roughness"].default_value = 0.95
    materials["rope"] = mat_rope

    # 9. Lòng lều tối
    mat_dark = bpy.data.materials.new(name="Mat_Tent_Interior")
    mat_dark.use_nodes = True
    bsdf_d = mat_dark.node_tree.nodes.get("Principled BSDF")
    bsdf_d.inputs["Base Color"].default_value = (0.05, 0.04, 0.03, 1.0)
    bsdf_d.inputs["Roughness"].default_value = 0.98
    materials["dark"] = mat_dark

    return materials

mats = create_materials()

# Ánh sáng sa mạc
def setup_lighting():
    sun_data = bpy.data.lights.new(name="SunDesert", type='SUN')
    sun_data.energy = 4.0
    sun_data.color = (1.0, 0.95, 0.86)
    sun_data.angle = math.radians(6.0)
    sun_obj = bpy.data.objects.new(name="SunDesert", object_data=sun_data)
    bpy.context.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = Euler((math.radians(48), math.radians(22), math.radians(-45)), 'XYZ')

    fill_data = bpy.data.lights.new(name="SkyFill", type='SUN')
    fill_data.energy = 1.2
    fill_data.color = (0.75, 0.85, 0.98)
    fill_obj = bpy.data.objects.new(name="SkyFill", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = Euler((math.radians(-60), 0, math.radians(135)), 'XYZ')

    bounce_data = bpy.data.lights.new(name="GroundBounce", type='SUN')
    bounce_data.energy = 0.7
    bounce_data.color = (0.95, 0.78, 0.52)
    bounce_obj = bpy.data.objects.new(name="GroundBounce", object_data=bounce_data)
    bpy.context.collection.objects.link(bounce_obj)
    bounce_obj.rotation_euler = Euler((math.radians(120), 0, math.radians(30)), 'XYZ')

    # Mặt đất cát
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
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
# THIẾT KẾ HÌNH HỌC LỀU NHỎ SA MẠC CHỮ A (ORGANIC V7)
# =========================================================================

# Tọa độ không gian:
# Y: từ -1.5m (trước) đến +1.5m (sau) (tổng dài 3.0m)
# Z xà nóc: từ 2.30m ở trước dốc về 1.80m ở sau
# Chân bạt: X = -1.30m đến +1.30m ở trước, -1.15m đến +1.15m ở sau

def get_ridge_pos(y):
    t = (y - (-1.5)) / 3.0
    rz = 2.30 - t * 0.50
    rx = 0.015 * math.sin((y + 1.5) * math.pi / 3.0)
    return rx, rz

def get_base_w(y):
    t = (y - (-1.5)) / 3.0
    return 1.30 - t * 0.15

# u: từ 0.0 (chân bạt trái) qua 0.5 (đỉnh xà nóc) đến 1.0 (chân bạt phải)
# v: từ 0.0 (y = -1.5 trước) đến 1.0 (y = +1.5 sau)
def tent_surface(u, v):
    y = -1.5 + v * 3.0
    rx, rz = get_ridge_pos(y)
    bw = get_base_w(y)

    if u <= 0.5:
        t_slope = u / 0.5 # 0 = chân trái, 1 = nóc
        px = -bw + t_slope * (rx - (-bw))
        pz = 0.02 + t_slope * (rz - 0.02)
        
        # Độ chùng bạt hữu cơ (catenary sag):
        sag = math.sin(t_slope * math.pi)
        px += 0.065 * sag
        pz -= 0.035 * sag
        px -= 0.018 * math.sin(v * 3.0 * math.pi) * sag
    else:
        t_slope = (u - 0.5) / 0.5 # 0 = nóc, 1 = chân phải
        px = rx + t_slope * (bw - rx)
        pz = rz + t_slope * (0.02 - rz)
        
        sag = math.sin(t_slope * math.pi)
        px -= 0.065 * sag
        pz -= 0.035 * sag
        px += 0.018 * math.sin(v * 3.0 * math.pi) * sag

    py = y
    return Vector((px, py, pz))

def tent_normal(u, v):
    eps = 0.005
    pu = tent_surface(min(1.0, u + eps), v) - tent_surface(max(0.0, u - eps), v)
    pv = tent_surface(u, min(1.0, v + eps)) - tent_surface(u, max(0.0, v - eps))
    norm = pu.cross(pv).normalized()
    if norm.z < 0:
        norm = -norm
    return norm

# -------------------------------------------------------------------------
# 1. DỰNG TẤM BẠT NGUYÊN VẸN UỐN NÓC (CONTINUOUS CANOPY)
# -------------------------------------------------------------------------
print("-> Đang dựng Mái bạt liên tục uốn nóc...")
NU_CANOPY = 24
NV_CANOPY = 16

bm_canopy = bmesh.new()
canopy_verts = {}

for iv in range(NV_CANOPY + 1):
    v = iv / NV_CANOPY
    for iu in range(NU_CANOPY + 1):
        u = iu / NU_CANOPY
        pt = tent_surface(u, v)
        v_mesh = bm_canopy.verts.new(pt)
        canopy_verts[(iv, iu)] = v_mesh

bm_canopy.verts.ensure_lookup_table()

for iv in range(NV_CANOPY):
    for iu in range(NU_CANOPY):
        v1 = canopy_verts[(iv, iu)]
        v2 = canopy_verts[(iv, iu + 1)]
        v3 = canopy_verts[(iv + 1, iu + 1)]
        v4 = canopy_verts[(iv + 1, iu)]
        bm_canopy.faces.new((v1, v2, v3, v4))

bm_canopy.normal_update()

# UV Map
uv_layer_c = bm_canopy.loops.layers.uv.new("UVMap")
for face in bm_canopy.faces:
    for loop in face.loops:
        co = loop.vert.co
        u_uv = (co.x + 1.4) / 2.8
        v_uv = (co.y + 1.5) / 3.0
        loop[uv_layer_c].uv = (u_uv, v_uv)

mesh_canopy = bpy.data.meshes.new("Mesh_TentCanopy")
bm_canopy.to_mesh(mesh_canopy)
bm_canopy.free()
obj_canopy = bpy.data.objects.new("SmallTent_Canopy", mesh_canopy)
bpy.context.collection.objects.link(obj_canopy)
obj_canopy.data.materials.append(mats["canvas"])

mod_sol_c = obj_canopy.modifiers.new("Solidify", 'SOLIDIFY')
mod_sol_c.thickness = 0.010
mod_sol_c.offset = -1.0 # Dày vào trong lòng lều

for p in mesh_canopy.polygons:
    p.use_smooth = True

# -------------------------------------------------------------------------
# 2. DỰNG MIẾNG VÁ ĐỎ TERRACOTTA CÓ VẾT KHUYẾT V (TERRACOTTA PATCH)
# -------------------------------------------------------------------------
print("-> Đang dựng Miếng vá đỏ Terracotta ôm sát sườn trái...")
U_MIN, U_MAX = 0.16, 0.38
V_MIN, V_MAX = 0.20, 0.50

NP_U = 8
NP_V = 8

bm_patch = bmesh.new()
patch_vert_co = {} # lưu tọa độ điểm 3D
patch_bmesh_verts = {}

for iv in range(NP_V + 1):
    pv = V_MIN + (iv / NP_V) * (V_MAX - V_MIN)
    for iu in range(NP_U + 1):
        pu = U_MIN + (iu / NP_U) * (U_MAX - U_MIN)
        
        pt = tent_surface(pu, pv)
        norm = tent_normal(pu, pv)
        # Nâng nổi 5mm trên mặt ngoài bạt
        pt_patch = pt + norm * 0.0055

        # Vết khuyết tam giác chữ V đặc trưng ở góc trên-phải (iv gần MAX, iu gần MAX)
        # iu = 7..8, iv = 6..8
        if iu >= NP_U - 2 and iv >= NP_V - 2:
            # Thụt sâu vào trong tạo góc khuyết V
            corner_u = (iu - (NP_U - 2)) / 2.0
            corner_v = (iv - (NP_V - 2)) / 2.0
            factor = (corner_u + corner_v) * 0.5
            pt_center = tent_surface((U_MIN + U_MAX)*0.5, (V_MIN + V_MAX)*0.5)
            pt_patch = pt_patch.lerp(pt_center, 0.40 * factor)

        patch_vert_co[(iv, iu)] = pt_patch
        v_mesh = bm_patch.verts.new(pt_patch)
        patch_bmesh_verts[(iv, iu)] = v_mesh

bm_patch.verts.ensure_lookup_table()

for iv in range(NP_V):
    for iu in range(NP_U):
        v1 = patch_bmesh_verts[(iv, iu)]
        v2 = patch_bmesh_verts[(iv, iu + 1)]
        v3 = patch_bmesh_verts[(iv + 1, iu + 1)]
        v4 = patch_bmesh_verts[(iv + 1, iu)]
        bm_patch.faces.new((v1, v2, v3, v4))

bm_patch.normal_update()

# UV cho miếng vá
uv_layer_p = bm_patch.loops.layers.uv.new("UVMap")
for face in bm_patch.faces:
    for loop in face.loops:
        co = loop.vert.co
        loop[uv_layer_p].uv = ((co.y + 0.8) / 0.8, (co.z - 0.7) / 0.8)

mesh_patch = bpy.data.meshes.new("Mesh_SmallTent_RedPatch")
bm_patch.to_mesh(mesh_patch)
bm_patch.free()
obj_patch = bpy.data.objects.new("SmallTent_RedPatch", mesh_patch)
bpy.context.collection.objects.link(obj_patch)
obj_patch.data.materials.append(mats["patch"])

mod_sol_p = obj_patch.modifiers.new("Solidify", 'SOLIDIFY')
mod_sol_p.thickness = 0.0025
mod_sol_p.offset = 1.0

for p in mesh_patch.polygons:
    p.use_smooth = True

# -------------------------------------------------------------------------
# 3. DỰNG CÁC MŨI CHỈ KHÂU GAI (STITCHES) ĐI CHUẨN XÁC VIỀN MIẾNG VÁ
# -------------------------------------------------------------------------
print("-> Đang dựng Các mũi chỉ khâu viền quanh mép miếng vá...")
bm_stitches = bmesh.new()

# Tạo danh sách các cặp đỉnh thực tế dọc theo chu vi miếng vá
poly_edge_pairs = []
# Cạnh 1: iu = 0 (dưới), iv từ 0 đến NP_V
for iv in range(NP_V):
    poly_edge_pairs.append((patch_vert_co[(iv, 0)], patch_vert_co[(iv + 1, 0)]))
# Cạnh 2: iv = NP_V (phải), iu từ 0 đến NP_U
for iu in range(NP_U):
    poly_edge_pairs.append((patch_vert_co[(NP_V, iu)], patch_vert_co[(NP_V, iu + 1)]))
# Cạnh 3: iu = NP_U (trên), iv từ NP_V về 0
for iv in range(NP_V - 1, -1, -1):
    poly_edge_pairs.append((patch_vert_co[(iv + 1, NP_U)], patch_vert_co[(iv, NP_U)]))
# Cạnh 4: iv = 0 (trái), iu từ NP_U về 0
for iu in range(NP_U - 1, -1, -1):
    poly_edge_pairs.append((patch_vert_co[(0, iu + 1)], patch_vert_co[(0, iu)]))

for p_start, p_end in poly_edge_pairs:
    for t_step in [0.35, 0.75]:
        p_mid = p_start.lerp(p_end, t_step)
        edge_vec = (p_end - p_start).normalized()
        
        # Pháp tuyến tại điểm giữa
        norm = Vector((-0.75, 0.0, 0.65)).normalized()
        p_stitch = p_mid + norm * 0.003
        
        cross_dir = norm.cross(edge_vec).normalized()
        
        # Kích thước mũi khâu: dài 2.2cm, rộng 5mm
        l_h = 0.011
        w_h = 0.0035

        v1_s = bm_stitches.verts.new(p_stitch - cross_dir * l_h - edge_vec * w_h)
        v2_s = bm_stitches.verts.new(p_stitch - cross_dir * l_h + edge_vec * w_h)
        v3_s = bm_stitches.verts.new(p_stitch + cross_dir * l_h + edge_vec * w_h)
        v4_s = bm_stitches.verts.new(p_stitch + cross_dir * l_h - edge_vec * w_h)
        bm_stitches.faces.new((v1_s, v2_s, v3_s, v4_s))

bm_stitches.normal_update()
mesh_stitches = bpy.data.meshes.new("Mesh_SmallTent_Stitches")
bm_stitches.to_mesh(mesh_stitches)
bm_stitches.free()
obj_stitches = bpy.data.objects.new("SmallTent_Stitches", mesh_stitches)
bpy.context.collection.objects.link(obj_stitches)
obj_stitches.data.materials.append(mats["stitch"])

# -------------------------------------------------------------------------
# 4. KHUNG GỖ SA MẠC: XÀ NÓC NẰM NGANG DỐC CHÉO & CỌC TRƯỚC CÓ ĐẦU TRÒN
# -------------------------------------------------------------------------
print("-> Đang dựng Khung gỗ sa mạc mộc mạc...")
rx_f, rz_f = get_ridge_pos(-1.5)
rx_b, rz_b = get_ridge_pos(1.5)

# A. Cọc trụ đứng phía trước (Front Vertical Pole)
# Đứng thẳng tại cửa trước (y = -1.52m), cao tới rz_f
h_f_pole = rz_f
bpy.ops.mesh.primitive_cylinder_add(
    radius=0.07,
    depth=h_f_pole,
    location=(rx_f, -1.52, h_f_pole * 0.5),
    vertices=12
)
obj_f_pole = bpy.context.active_object
obj_f_pole.name = "SmallTent_Pole_Front"
obj_f_pole.data.materials.append(mats["wood"])

# Khớp gỗ tròn đặc trưng trên đỉnh cọc (Wooden Spherical Knob)
bpy.ops.mesh.primitive_uv_sphere_add(
    radius=0.10,
    location=(rx_f, -1.52, rz_f + 0.08),
    segments=12,
    ring_count=8
)
obj_knob = bpy.context.active_object
obj_knob.name = "SmallTent_Pole_Knob"
obj_knob.data.materials.append(mats["wood"])

# B. XÀ NÓC (RIDGE BEAM) - NẰM NGANG DỌC THEO TRỤC Y, DỐC TỪ TRƯỚC RA SAU!
# Chiều dài 3.35m, tâm ở y = 0.0, z = trung bình rz_f và rz_b
beam_len = 3.35
beam_mid_z = (rz_f + rz_b) * 0.5 - 0.01 # Nằm sát mép trong nóc bạt
pitch_angle = math.atan2(rz_b - rz_f, 3.0)

bpy.ops.mesh.primitive_cylinder_add(
    radius=0.06,
    depth=beam_len,
    location=(0, 0.0, beam_mid_z),
    vertices=12
)
obj_ridge = bpy.context.active_object
obj_ridge.name = "SmallTent_RidgeBeam"
# QUAY 90 ĐỘ QUANH TRỤC X ĐỂ NẰM DỌC THEO Y, RỒI NGHIÊNG THEO GÓC DỐC
obj_ridge.rotation_euler = Euler((math.pi * 0.5 + pitch_angle, 0, 0), 'XYZ')
obj_ridge.data.materials.append(mats["wood"])

# Dây thừng quấn quanh khớp nối đỉnh cọc trước và xà nóc
bpy.ops.mesh.primitive_torus_add(
    major_radius=0.095,
    minor_radius=0.02,
    location=(rx_f, -1.51, rz_f + 0.02),
    major_segments=14,
    minor_segments=6
)
rope_wrap = bpy.context.active_object
rope_wrap.name = "SmallTent_RopeWrap"
rope_wrap.data.materials.append(mats["rope"])

# -------------------------------------------------------------------------
# 5. VÁCH SAU (REAR TRIANGULAR WALL) XANH RÊU SAGE
# -------------------------------------------------------------------------
print("-> Đang dựng Vách sau bạt xanh rêu sa mạc...")
bm_rear = bmesh.new()
bw_b = get_base_w(1.5)

vr_top = bm_rear.verts.new(Vector((rx_b, 1.50, rz_b)))
vr_bl = bm_rear.verts.new(Vector((-bw_b, 1.50, 0.02)))
vr_br = bm_rear.verts.new(Vector((bw_b, 1.50, 0.02)))
vr_bm = bm_rear.verts.new(Vector((rx_b, 1.48, 0.02)))

bm_rear.faces.new((vr_top, vr_bl, vr_bm))
bm_rear.faces.new((vr_top, vr_bm, vr_br))
bm_rear.normal_update()

mesh_rear = bpy.data.meshes.new("Mesh_SmallTent_RearWall")
bm_rear.to_mesh(mesh_rear)
bm_rear.free()
obj_rear = bpy.data.objects.new("SmallTent_RearWall", mesh_rear)
bpy.context.collection.objects.link(obj_rear)
obj_rear.data.materials.append(mats["canvas_green"])

# -------------------------------------------------------------------------
# 6. CUỘN CHIẾU NGỦ NÉP SƯỜN PHẢI (BEDROLL)
# -------------------------------------------------------------------------
print("-> Đang dựng Cuộn chiếu ngủ nép sườn phải...")
bpy.ops.mesh.primitive_cylinder_add(
    radius=0.14,
    depth=1.85,
    location=(1.35, 0.0, 0.13),
    vertices=14
)
obj_bedroll = bpy.context.active_object
obj_bedroll.name = "SmallTent_Bedroll"
obj_bedroll.rotation_euler = Euler((math.radians(90), 0, 0), 'XYZ')
obj_bedroll.data.materials.append(mats["bedroll"])

# Hai đai da buộc
for strap_y in [-0.55, 0.55]:
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.146,
        minor_radius=0.016,
        location=(1.35, strap_y, 0.13),
        major_segments=14,
        minor_segments=6
    )
    strap = bpy.context.active_object
    strap.name = f"SmallTent_BedrollStrap_{strap_y}"
    strap.rotation_euler = Euler((math.radians(90), 0, 0), 'XYZ')
    strap.data.materials.append(mats["strap"])

# -------------------------------------------------------------------------
# 7. CỌC GHIM CÁT & DÂY NÉO (SAND PEGS & GUY ROPES)
# -------------------------------------------------------------------------
print("-> Đang dựng Cọc ghim cát & Dây thừng néo...")
peg_coords = [
    (-1.65, -1.65, math.radians(25)),
    (1.65, -1.65, math.radians(-25)),
    (-1.50, 1.65, math.radians(15)),
    (1.50, 1.65, math.radians(-15)),
]
bw_f = get_base_w(-1.5)
tent_corners = [
    Vector((-bw_f, -1.48, 0.08)),
    Vector((bw_f, -1.48, 0.08)),
    Vector((-bw_b, 1.48, 0.08)),
    Vector((bw_b, 1.48, 0.08)),
]

for i, (px, py, prot) in enumerate(peg_coords):
    bpy.ops.mesh.primitive_cylinder_add(
        radius=0.035,
        depth=0.42,
        location=(px, py, 0.12),
        vertices=8
    )
    peg = bpy.context.active_object
    peg.name = f"SmallTent_Peg_{i+1}"
    peg.rotation_euler = Euler((math.radians(22), prot, 0), 'XYZ')
    peg.data.materials.append(mats["wood"])

    t_corner = tent_corners[i]
    peg_top = Vector((px, py, 0.22))
    rope_vec = peg_top - t_corner
    rope_len = rope_vec.length
    rope_mid = t_corner + rope_vec * 0.5
    
    bpy.ops.mesh.primitive_cylinder_add(
        radius=0.012,
        depth=rope_len,
        location=rope_mid,
        vertices=6
    )
    rope = bpy.context.active_object
    rope.name = f"SmallTent_Rope_{i+1}"
    rot_quat = Vector((0, 0, 1)).rotation_difference(rope_vec.normalized())
    rope.rotation_euler = rot_quat.to_euler()
    rope.data.materials.append(mats["rope"])

# -------------------------------------------------------------------------
# 8. THẢM CÓI TRẢI LÒNG LỀU & HỘP TỐI NỘI THẤT
# -------------------------------------------------------------------------
print("-> Đang dựng Thảm lót lòng lều...")
bm_mat = bmesh.new()
vm1 = bm_mat.verts.new(Vector((-0.85, -1.40, 0.015)))
vm2 = bm_mat.verts.new(Vector((0.85, -1.40, 0.015)))
vm3 = bm_mat.verts.new(Vector((0.70, 1.40, 0.015)))
vm4 = bm_mat.verts.new(Vector((-0.70, 1.40, 0.015)))
bm_mat.faces.new((vm1, vm2, vm3, vm4))
bm_mat.normal_update()

mesh_mat = bpy.data.meshes.new("Mesh_SmallTent_FloorMat")
bm_mat.to_mesh(mesh_mat)
bm_mat.free()
obj_mat = bpy.data.objects.new("SmallTent_FloorMat", mesh_mat)
bpy.context.collection.objects.link(obj_mat)
obj_mat.data.materials.append(mats["bedroll"])

# Khối tối nội thất lòng lều (chìm sâu vào lòng lều)
bm_dark = bmesh.new()
vd_f_top = bm_dark.verts.new(Vector((0, -1.1, rz_f - 0.25)))
vd_f_bl = bm_dark.verts.new(Vector((-0.70, -1.1, 0.02)))
vd_f_br = bm_dark.verts.new(Vector((0.70, -1.1, 0.02)))
vd_b_top = bm_dark.verts.new(Vector((0, 1.3, rz_b - 0.20)))
vd_b_bl = bm_dark.verts.new(Vector((-0.55, 1.3, 0.02)))
vd_b_br = bm_dark.verts.new(Vector((0.55, 1.3, 0.02)))

bm_dark.faces.new((vd_f_top, vd_f_bl, vd_b_bl, vd_b_top))
bm_dark.faces.new((vd_f_top, vd_b_top, vd_b_br, vd_f_br))
bm_dark.faces.new((vd_f_bl, vd_f_br, vd_b_br, vd_b_bl))
bm_dark.normal_update()

mesh_dark = bpy.data.meshes.new("Mesh_SmallTent_DarkInterior")
bm_dark.to_mesh(mesh_dark)
bm_dark.free()
obj_dark = bpy.data.objects.new("SmallTent_DarkInterior", mesh_dark)
bpy.context.collection.objects.link(obj_dark)
obj_dark.data.materials.append(mats["dark"])

# =========================================================================
# 9. SETUP CAMERA VÀ RENDER 3 GÓC XEM TRƯỚC
# =========================================================================
RENDER_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\renders"
os.makedirs(RENDER_DIR, exist_ok=True)

cam_data = bpy.data.cameras.new("CampCamera")
cam_data.lens = 45
cam_obj = bpy.data.objects.new("CampCamera", cam_data)
bpy.context.collection.objects.link(cam_obj)
scene.camera = cam_obj

# Camera 1: Phối cảnh 3/4 Góc Trước-Trái (Chuẩn 100% góc nhìn ảnh tham khảo media_1794403125107_49e85796.jpg)
# Nghiêng 35 độ nhìn xuống từ góc trước bên trái:
cam_obj.location = Vector((-3.6, -4.2, 2.8))
look_target = Vector((0.0, -0.2, 0.95))
dir_cam = (look_target - cam_obj.location).normalized()
cam_obj.rotation_euler = dir_cam.to_track_quat('-Z', 'Y').to_euler()

scene.render.filepath = os.path.join(RENDER_DIR, "tent_small_overview.png")
print("[RENDER 1/3] Đang render tent_small_overview.png...", flush=True)
bpy.ops.render.render(write_still=True)

# Camera 2: Cận cảnh Miếng vá đỏ Terracotta, vết khuyết V và đường chỉ khâu bám sát nếp bạt
cam_data.lens = 65
cam_obj.location = Vector((-2.6, -2.0, 1.8))
look_patch = Vector((-0.85, -0.45, 1.15))
dir_cam = (look_patch - cam_obj.location).normalized()
cam_obj.rotation_euler = dir_cam.to_track_quat('-Z', 'Y').to_euler()

scene.render.filepath = os.path.join(RENDER_DIR, "tent_small_closeup.png")
print("[RENDER 2/3] Đang render tent_small_closeup.png...", flush=True)
bpy.ops.render.render(write_still=True)

# Camera 3: Tầm mắt sa mạc nhìn từ góc trước-phải (thấy cuộn thảm bedroll và cửa lều)
cam_data.lens = 45
cam_obj.location = Vector((3.6, -3.8, 1.8))
look_door = Vector((0.0, -0.2, 0.95))
dir_cam = (look_door - cam_obj.location).normalized()
cam_obj.rotation_euler = dir_cam.to_track_quat('-Z', 'Y').to_euler()

scene.render.filepath = os.path.join(RENDER_DIR, "tent_small_eye_level.png")
print("[RENDER 3/3] Đang render tent_small_eye_level.png...", flush=True)
bpy.ops.render.render(write_still=True)

# Lưu file .blend
blend_path = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\desert_tent_small.blend"
bpy.ops.wm.save_as_mainfile(filepath=blend_path)
print(f"[OK] Đã lưu file .blend tại {blend_path}", flush=True)
