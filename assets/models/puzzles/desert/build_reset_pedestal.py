"""
Script xây dựng mô hình 3D cho DesertResetPedestal (Trụ đá thiết lập lại câu đố) bằng Blender 5.2.
Phong cách: Kiến trúc sa thạch cổ đại bát giác, đài sen đồng cổ với 4 chấu vuốt cong ôm giữ ngọc,
rãnh cổ tự chạm khắc, đỉnh trụ đặt viên ngọc tinh thể hổ phách hai chóp phát quang ấm áp.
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
    tex_amber_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_amber_crystal.png"))

    # 1. Mat_Sandstone_Main (Sa thạch thân trụ vàng ấm có vân thớ sa mạc)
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

    # 2. Mat_Sandstone_Dark (Sa thạch sẫm chân đế bát giác)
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

    # 3. Mat_Ancient_Bronze (Đồng cổ đài sen và đai nẹp đinh tán)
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

    # 4. Mat_Runic_Turquoise (Rãnh cổ tự ngọc lam khảm dọc thân trụ)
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
    bsdf_r.inputs["Emission Strength"].default_value = 4.2
    materials["rune"] = mat_rune

    # 5. Mat_Amber_Crystal (Viên ngọc tinh thể hổ phách cổ đại trên đỉnh)
    mat_amber = bpy.data.materials.new(name="Mat_Amber_Crystal")
    mat_amber.use_nodes = True
    nodes_a = mat_amber.node_tree.nodes
    links_a = mat_amber.node_tree.links
    bsdf_a = nodes_a.get("Principled BSDF")
    bsdf_a.inputs["Roughness"].default_value = 0.08
    bsdf_a.inputs["Metallic"].default_value = 0.0
    tex_node_a = nodes_a.new('ShaderNodeTexImage')
    tex_node_a.image = tex_amber_img
    links_a.new(tex_node_a.outputs['Color'], bsdf_a.inputs['Base Color'])
    links_a.new(tex_node_a.outputs['Color'], bsdf_a.inputs['Emission Color'])
    bsdf_a.inputs["Emission Strength"].default_value = 2.0
    materials["amber"] = mat_amber

    return materials

mats = create_materials()


# ==========================================
# 3. CÁC HÀM TẠO MESH HÌNH HỌC VỚI UV MAPPING
# ==========================================
def apply_box_uv(bm):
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

    apply_box_uv(bm)
    bm.to_mesh(mesh)
    bm.free()

    obj.location = location
    obj.data.materials.append(material)
    return obj


def add_octagonal_prism(collection, name, r_bot, r_top, height, location, material, bevel_width=0.02):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)

    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8, radius1=r_bot, radius2=r_top, depth=height)

    if bevel_width > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel_width, segments=2, profile=0.5, affect='EDGES')

    apply_box_uv(bm)
    bm.to_mesh(mesh)
    bm.free()

    obj.location = location
    obj.data.materials.append(material)
    return obj


def add_retention_claw(collection, name, ang, r_base, r_top, r_tip, z_base, z_top, z_tip, material):
    """
    Tạo 1 móng vuốt đồng cổ nguyên khối (Solid Arched Claw) ôm chặt lấy viên ngọc:
    - Chân móng gắn trên vành đài sen
    - Thân móng cong vươn lên
    - Mũi móng quặp sát vào mặt ngọc
    """
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)

    bm = bmesh.new()
    thick_w = 0.048 # bề rộng
    thick_d = 0.038 # độ dày

    def profile_at(r, z):
        ur = Vector((math.cos(ang), math.sin(ang), 0))
        ut = Vector((-math.sin(ang), math.cos(ang), 0))
        center = ur * r + Vector((0, 0, z))
        p1 = center - ut * (thick_w*0.5) - ur * (thick_d*0.5)
        p2 = center + ut * (thick_w*0.5) - ur * (thick_d*0.5)
        p3 = center + ut * (thick_w*0.5) + ur * (thick_d*0.5)
        p4 = center - ut * (thick_w*0.5) + ur * (thick_d*0.5)
        return [bm.verts.new(p1), bm.verts.new(p2), bm.verts.new(p3), bm.verts.new(p4)]

    s1 = profile_at(r_base, z_base)
    s2 = profile_at(r_top, z_top)
    s3 = profile_at(r_tip, z_tip)

    for i in range(4):
        i_next = (i + 1) % 4
        bm.faces.new((s1[i], s1[i_next], s2[i_next], s2[i]))
        bm.faces.new((s2[i], s2[i_next], s3[i_next], s3[i]))

    # Nắp đáy và nắp mũi
    bm.faces.new((s1[3], s1[2], s1[1], s1[0]))
    bm.faces.new((s3[0], s3[1], s3[2], s3[3]))

    bm.normal_update()
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.005, segments=2, profile=0.5, affect='EDGES')
    apply_box_uv(bm)
    bm.to_mesh(mesh)
    bm.free()

    obj.data.materials.append(material)
    return obj


def add_bipyramidal_crystal(collection, name, radius, h_cap, h_prism, location, material):
    """
    Tạo viên ngọc tinh thể giác cắt hai chóp (Faceted Hexagonal Bipyramid):
    - Đỉnh chóp trên
    - Vành đai lăng trụ lục giác giữa
    - Đỉnh chóp dưới
    """
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)

    bm = bmesh.new()
    n_sides = 6

    z_top_apex = h_prism * 0.5 + h_cap
    z_top_ring = h_prism * 0.5
    z_bot_ring = -h_prism * 0.5
    z_bot_apex = -(h_prism * 0.5 + h_cap)

    v_top_apex = bm.verts.new((0, 0, z_top_apex))
    v_bot_apex = bm.verts.new((0, 0, z_bot_apex))

    verts_top_ring = []
    verts_bot_ring = []
    for i in range(n_sides):
        ang = i * (2 * math.pi / n_sides)
        x = radius * math.cos(ang)
        y = radius * math.sin(ang)
        verts_top_ring.append(bm.verts.new((x, y, z_top_ring)))
        verts_bot_ring.append(bm.verts.new((x, y, z_bot_ring)))

    for i in range(n_sides):
        i_next = (i + 1) % n_sides
        # 1. Chóp trên (Top pyramid facets)
        bm.faces.new((v_top_apex, verts_top_ring[i], verts_top_ring[i_next]))
        # 2. Vành giữa (Equatorial prism quad facets)
        bm.faces.new((verts_top_ring[i], verts_bot_ring[i], verts_bot_ring[i_next], verts_top_ring[i_next]))
        # 3. Chóp dưới (Bottom pyramid facets)
        bm.faces.new((v_bot_apex, verts_bot_ring[i_next], verts_bot_ring[i]))

    bm.normal_update()
    apply_box_uv(bm)
    bm.to_mesh(mesh)
    bm.free()

    obj.location = location
    obj.data.materials.append(material)
    return obj


# ==========================================
# 4. XÂY DỰNG MÔ HÌNH DesertResetPedestal
# ==========================================
col_pedestal = bpy.data.collections.new("DesertResetPedestal")
scene.collection.children.link(col_pedestal)

def build_reset_pedestal(ox=0.0):
    # 1. Chân đế sa thạch bát giác giật 2 cấp:
    # Cấp 1 (sát cát): Bán kính 0.74m -> 0.70m, cao 0.15m (Z = 0.075)
    add_octagonal_prism(col_pedestal, "Base_Tier1", 0.74, 0.70, 0.15, (ox, 0.0, 0.075), mats["dark"], 0.02)
    # Cấp 2: Bán kính 0.64m -> 0.58m, cao 0.15m (Z = 0.225)
    add_octagonal_prism(col_pedestal, "Base_Tier2", 0.64, 0.58, 0.15, (ox, 0.0, 0.225), mats["dark"], 0.02)

    # Viền đai đồng chân đế
    add_octagonal_prism(col_pedestal, "Base_Bronze_Ring", 0.66, 0.66, 0.035, (ox, 0.0, 0.29), mats["bronze"], 0.006)

    # 2. Thân cột sa thạch bát giác: Z = 0.30 -> 0.95 (tâm Z = 0.625, cao 0.65m)
    add_octagonal_prism(col_pedestal, "Pillar_Column", 0.48, 0.44, 0.65, (ox, 0.0, 0.625), mats["main"], 0.02)

    # Đai đồng giữa cột (Central Bronze Belt) có đinh tán
    add_octagonal_prism(col_pedestal, "Pillar_Central_Belt", 0.49, 0.49, 0.06, (ox, 0.0, 0.625), mats["bronze"], 0.008)

    # 4 đinh tán đồng nổi ở 4 hướng chính trên đai
    for ang, tag in [(0, "E"), (math.pi*0.5, "N"), (math.pi, "W"), (math.pi*1.5, "S")]:
        dx = 0.495 * math.cos(ang)
        dy = 0.495 * math.sin(ang)
        add_beveled_box(col_pedestal, f"Belt_Rivet_{tag}", (0.024, 0.024, 0.024), (ox + dx, dy, 0.625), mats["bronze"], 0.005)

    # 4 Rãnh khảm Cổ tự ngọc lam phát quang chạy dọc thân cột
    for ang, tag in [(0, "E"), (math.pi*0.5, "N"), (math.pi, "W"), (math.pi*1.5, "S")]:
        dx = 0.45 * math.cos(ang)
        dy = 0.45 * math.sin(ang)
        add_beveled_box(col_pedestal, f"Rune_Vertical_{tag}", (0.04, 0.04, 0.52), (ox + dx, dy, 0.625), mats["rune"], 0.004)

    # 3. Đài sen đồng cổ đỡ ngọc (Ancient Bronze Capital / Chalice): Z = 0.95 -> 1.18 (tâm Z = 1.065, cao 0.23m)
    add_octagonal_prism(col_pedestal, "Capital_Lower", 0.44, 0.56, 0.15, (ox, 0.0, 1.025), mats["bronze"], 0.012)
    add_octagonal_prism(col_pedestal, "Capital_Rim", 0.58, 0.58, 0.08, (ox, 0.0, 1.14), mats["bronze"], 0.010)

    # Lòng đĩa đỡ sa thạch sẫm
    add_octagonal_prism(col_pedestal, "Capital_Basin", 0.42, 0.42, 0.03, (ox, 0.0, 1.175), mats["dark"], 0.005)

    # 4. 4 Chấu / móng vuốt đồng cổ nguyên khối uốn cong ôm giữ viên ngọc:
    for ang, tag in [(math.radians(45), "NE"), (math.radians(135), "NW"), (math.radians(225), "SW"), (math.radians(315), "SE")]:
        # Vuốt cong từ vành (r=0.42, z=1.16) lên đỉnh (r=0.44, z=1.34) rồi quặp vào ngọc (r=0.27, z=1.37)
        add_retention_claw(col_pedestal, f"Claw_{tag}", ang, 0.42, 0.44, 0.27, 1.16, 1.34, 1.37, mats["bronze"])

        # Đinh tán tròn gia cố ở chân mỗi móng vuốt
        cx = ox + 0.48 * math.cos(ang)
        cy = 0.48 * math.sin(ang)
        add_beveled_box(col_pedestal, f"Claw_Rivet_{tag}", (0.022, 0.022, 0.022), (cx, cy, 1.15), mats["bronze"], 0.004)

    # 5. Viên ngọc tinh thể hổ phách 2 chóp lục giác (Faceted Hexagonal Bipyramidal Crystal):
    # Chiều cao tổng: 0.44m (h_cap = 0.17m, h_prism = 0.10m), bán kính 0.26m.
    # Đặt tại tâm Z = 1.37m (đáy tại 1.13m, đỉnh tại 1.61m).
    crystal_obj = add_bipyramidal_crystal(col_pedestal, "Amber_Crystal", 0.26, 0.17, 0.10, (ox, 0.0, 1.37), mats["amber"])
    crystal_obj.rotation_euler = Euler((0, 0, math.radians(15)), 'XYZ')

build_reset_pedestal(0.0)


# ==========================================
# 5. SÂN KHẤU, ĐÈN & CAMERA STUDIO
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
sun_data.energy = 5.0
sun_data.color = (1.0, 0.94, 0.82)
sun_obj = bpy.data.objects.new("Sun_Desert", sun_data)
col_stage.objects.link(sun_obj)
sun_obj.location = (8.0, -12.0, 16.0)
sun_obj.rotation_euler = Euler((math.radians(52), math.radians(12), math.radians(32)), 'XYZ')

# Đèn phản xạ Bầu trời (Fill Sky Light)
fill_data = bpy.data.lights.new(name="Fill_Sky", type='AREA')
fill_data.energy = 180.0
fill_data.size = 12.0
fill_data.color = (0.72, 0.84, 1.0)
fill_obj = bpy.data.objects.new("Fill_Sky", fill_data)
col_stage.objects.link(fill_obj)
fill_obj.location = (-8.0, -10.0, 10.0)
fill_obj.rotation_euler = Euler((math.radians(50), 0, math.radians(-38)), 'XYZ')

# Đèn viền sau (Rim Light): Tôn rõ mép cạnh
rim_data = bpy.data.lights.new(name="Rim_Light", type='AREA')
rim_data.energy = 320.0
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
# 6. LƯU .BLEND VÀ RENDER CÁC GÓC DUYỆT
# ==========================================
output_blend = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_reset_pedestal.blend"
output_renders_dir = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\renders"
os.makedirs(output_renders_dir, exist_ok=True)

# Cập nhật BSDF fallback để glTF nhận đúng
for name, col in [
    ('Mat_Sandstone_Main', (0.80, 0.62, 0.38, 1.0)),
    ('Mat_Sandstone_Dark', (0.44, 0.30, 0.17, 1.0)),
    ('Mat_Ancient_Bronze', (0.68, 0.46, 0.22, 1.0)),
    ('Mat_Runic_Turquoise', (0.18, 0.94, 0.86, 1.0)),
    ('Mat_Amber_Crystal', (0.95, 0.44, 0.06, 1.0))
]:
    m = mats.get(name.split('_')[1].lower())
    if m and m.node_tree:
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = col

# Lưu .blend
bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print(f"[OK] Saved .blend to: {output_blend}")

# 1. Render Toàn cảnh (Overview Perspective): Bao trọn cả trụ đá từ chân đế đến đỉnh ngọc trên nền cát
setup_camera(cam_obj, (0.0, -4.6, 2.5), (0.0, 0.0, 0.82))
scene.render.filepath = os.path.join(output_renders_dir, "reset_render_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered overview to {scene.render.filepath}")

# 2. Render Cận cảnh Trạng thái Chờ (Dormant Closeup): Ngắm cận cảnh đài sen đồng và viên ngọc hổ phách
setup_camera(cam_obj, (-1.2, -1.8, 1.7), (0.0, 0.0, 1.25))
scene.render.filepath = os.path.join(output_renders_dir, "reset_render_closeup_dormant.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered dormant closeup to {scene.render.filepath}")

# 3. Render Cận cảnh Trạng thái Kích hoạt Nháy sáng (Flashing Active Closeup): Khi nhận đòn quất đuôi
# Tăng Emission Strength của ngọc hổ phách lên 4.5
bsdf_amber = mats["amber"].node_tree.nodes.get("Principled BSDF")
bsdf_amber.inputs["Emission Strength"].default_value = 4.5
scene.render.filepath = os.path.join(output_renders_dir, "reset_render_closeup_flashing.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered flashing closeup to {scene.render.filepath}")

# Trả lại emission chuẩn
bsdf_amber.inputs["Emission Strength"].default_value = 1.2
bpy.ops.wm.save_as_mainfile(filepath=output_blend)

print("[RESET PEDESTAL BUILD & RENDER COMPLETE]")
