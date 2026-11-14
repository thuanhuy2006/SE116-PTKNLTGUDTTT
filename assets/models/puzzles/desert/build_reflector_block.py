"""
Script xây dựng mô hình 3D cho DesertReflectorBlock (Khối đá gương tinh thể phản xạ 90 độ) bằng Blender 5.2.
Phong cách: Kiến trúc sa thạch đền đài sa mạc cổ đại kết hợp nẹp đồng cổ đinh tán,
khe dẫn sáng chữ L tầm đạn bay (y = 1.25m), tấm gương tinh thể ngọc lam (Cyan Crystal Mirror)
đặt chéo 45 độ trong khung đồng chạm khắc, rãnh cổ tự phát quang dưới sàn khe dẫn sáng,
và nắp đỉnh trụ phẳng vững chãi làm bậc nhảy Sokoban (cao 2.0m).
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
    bg_node.inputs["Color"].default_value = (0.06, 0.05, 0.04, 1.0)
    bg_node.inputs["Strength"].default_value = 0.5


# ==========================================
# 2. VẬT LIỆU PBR SA MẠC CỔ ĐẠI (TEXTURES CHÂN THỰC)
# ==========================================
TEX_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\textures"

def create_materials():
    materials = {}

    tex_main_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_main.png"))
    tex_dark_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_dark.png"))
    tex_bronze_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_ancient_bronze.png"))
    tex_crystal_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_cyan_crystal.png"))
    tex_rune_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_cyan_rune.png"))

    # 1. Mat_Sandstone_Main (Sa thạch thân trụ vàng ấm sa mạc có vân thớ)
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

    # 2. Mat_Sandstone_Dark (Sa thạch sẫm chân đế và gờ diềm mái)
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

    # 3. Mat_Ancient_Bronze (Đồng cổ đai nẹp, khung gương và đinh tán)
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

    # 4. Mat_Cyan_Mirror (Gương tinh thể ngọc lam phản xạ cao lấp lánh)
    mat_mirror = bpy.data.materials.new(name="Mat_Cyan_Mirror")
    mat_mirror.use_nodes = True
    nodes_mir = mat_mirror.node_tree.nodes
    links_mir = mat_mirror.node_tree.links
    bsdf_mir = nodes_mir.get("Principled BSDF")
    bsdf_mir.inputs["Roughness"].default_value = 0.06
    bsdf_mir.inputs["Metallic"].default_value = 0.85
    tex_node_mir = nodes_mir.new('ShaderNodeTexImage')
    tex_node_mir.image = tex_crystal_img
    links_mir.new(tex_node_mir.outputs['Color'], bsdf_mir.inputs['Base Color'])
    links_mir.new(tex_node_mir.outputs['Color'], bsdf_mir.inputs['Emission Color'])
    bsdf_mir.inputs["Emission Strength"].default_value = 1.4
    materials["mirror"] = mat_mirror

    # 5. Mat_Runic_Turquoise (Rãnh cổ tự dẫn đường laser đạn dưới sàn khe)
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
    bsdf_r.inputs["Emission Strength"].default_value = 3.2
    materials["rune"] = mat_rune
    return materials

mats = create_materials()

# Collection chính chứa Model Reflector
col_reflector = bpy.data.collections.new("DesertReflectorBlock")
scene.collection.children.link(col_reflector)


# ==========================================
# 3. HÀM DỰNG HÌNH KHỐI CƠ BẢN VỚI UV MAPPING
# ==========================================
def add_beveled_box(collection, name, size, loc, mat, bevel_offset=0.02, rot=(0,0,0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    if bevel_offset > 0.001:
        bmesh.ops.bevel(bm, geom=bm.edges, offset=bevel_offset, segments=1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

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

    mesh = bpy.data.meshes.new(f"Mesh_{name}")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    return obj


# ==========================================
# 4. DỰNG MÔ HÌNH REFLECTOR BLOCK (BIẾN THỂ CHUẨN SW)
# ==========================================
def build_reflector_block(collection, prefix="Reflector", offset=(0, 0, 0), rot_z=0.0):
    ox, oy, oz = offset

    # Node cha nếu cần xoay quanh trục thẳng đứng Z
    parent_obj = bpy.data.objects.new(f"{prefix}_Root", None)
    collection.objects.link(parent_obj)
    parent_obj.location = (ox, oy, oz)
    parent_obj.rotation_euler = (0, 0, rot_z)

    def attach(obj):
        obj.parent = parent_obj

    # ------------------------------------------
    # 1. ĐẾ TRỤ SA THẠCH VỮNG CHẮC (Z = 0.0 .. 0.85m)
    # ------------------------------------------
    base_plinth = add_beveled_box(collection, f"{prefix}_BasePlinth", (1.94, 1.94, 0.22), (ox, oy, oz + 0.11), mats["dark"], 0.03)
    attach(base_plinth)

    base_bronze_belt = add_beveled_box(collection, f"{prefix}_BaseBelt", (1.96, 1.96, 0.06), (ox, oy, oz + 0.21), mats["bronze"], 0.01)
    attach(base_bronze_belt)

    base_body = add_beveled_box(collection, f"{prefix}_BaseBody", (1.82, 1.82, 0.63), (ox, oy, oz + 0.535), mats["main"], 0.025)
    attach(base_body)

    for cx, cy in [(-0.90, -0.90), (0.90, -0.90), (0.90, 0.90), (-0.90, 0.90)]:
        bracket = add_beveled_box(collection, f"{prefix}_Bracket_{cx}_{cy}", (0.16, 0.16, 0.32), (ox + cx, oy + cy, oz + 0.22), mats["bronze"], 0.015)
        attach(bracket)
        rivet = add_beveled_box(collection, f"{prefix}_Rivet_{cx}_{cy}", (0.04, 0.04, 0.04), (ox + cx * 1.02, oy + cy * 1.02, oz + 0.30), mats["bronze"], 0.005)
        attach(rivet)

    # ------------------------------------------
    # 2. TẦNG KHE DẪN SÁNG CHỮ L (Z = 0.85 .. 1.65m, TÂM Z = 1.25m)
    # Cấu hình SW chuẩn:
    # - Mở cổng Nam (-Y trong Blender, tương ứng +Z trong Godot)
    # - Mở cổng Tây (-X trong Blender, tương ứng -X trong Godot)
    # - Hai vách lưng đá đóng kín ở mặt Bắc (+Y) và mặt Đông (+X)
    # ------------------------------------------
    chamber_floor = add_beveled_box(collection, f"{prefix}_ChamberFloor", (1.80, 1.80, 0.04), (ox, oy, oz + 0.86), mats["dark"], 0.005)
    attach(chamber_floor)

    # Rãnh cổ tự ngọc lam dẫn sáng trên sàn (trục Nam -Y và trục Tây -X)
    rune_south = add_beveled_box(collection, f"{prefix}_Rune_South", (0.20, 0.82, 0.02), (ox, oy - 0.45, oz + 0.885), mats["rune"], 0.002)
    attach(rune_south)
    rune_west = add_beveled_box(collection, f"{prefix}_Rune_West", (0.82, 0.20, 0.02), (ox - 0.45, oy, oz + 0.885), mats["rune"], 0.002)
    attach(rune_west)

    # Vách lưng Bắc (+Y đóng kín): size 1.82 x 0.48 x 0.76m tại Y = +0.67m, Z = 1.26m
    wall_north = add_beveled_box(collection, f"{prefix}_Wall_North", (1.82, 0.48, 0.76), (ox, oy + 0.67, oz + 1.26), mats["main"], 0.025)
    attach(wall_north)

    # Vách lưng Đông (+X đóng kín): size 0.48 x 1.82 x 0.76m tại X = +0.67m, Z = 1.26m
    wall_east = add_beveled_box(collection, f"{prefix}_Wall_East", (0.48, 1.82, 0.76), (ox + 0.67, oy, oz + 1.26), mats["main"], 0.025)
    attach(wall_east)

    # Khối nối góc tường lưng Đông-Bắc (+X, +Y đóng kín):
    wall_corner = add_beveled_box(collection, f"{prefix}_Wall_Corner", (0.48, 0.48, 0.76), (ox + 0.67, oy + 0.67, oz + 1.26), mats["dark"], 0.02)
    attach(wall_corner)

    # Trụ góc nhỏ Tây-Nam (-X, -Y) đỡ mái: size 0.28 x 0.28 x 0.76m tại X = -0.77m, Y = -0.77m
    col_sw = add_beveled_box(collection, f"{prefix}_Col_SW", (0.28, 0.28, 0.76), (ox - 0.77, oy - 0.77, oz + 1.26), mats["dark"], 0.02)
    attach(col_sw)
    col_belt = add_beveled_box(collection, f"{prefix}_Col_Belt", (0.30, 0.30, 0.08), (ox - 0.77, oy - 0.77, oz + 1.26), mats["bronze"], 0.01)
    attach(col_belt)

    # ------------------------------------------
    # 3. KHUNG ĐỒNG & TẤM GƯƠNG TINH THỂ NGỌC LAM 45 ĐỘ
    # Đặt chéo -45 độ quanh trục Z:
    # Mặt phẳng gương chạy từ (-X, +Y) sang (+X, -Y)
    # Pháp tuyến mặt gương hướng thẳng về (-X, -Y) (hướng Nam & Tây mở cổng)
    # ------------------------------------------
    rot_mirror = (0, 0, math.radians(-45)) # -45 độ quanh trục Z

    # Bệ đỡ khung đồng dưới sàn nghiêng
    mirror_base_mount = add_beveled_box(
        collection, f"{prefix}_MirrorMount",
        (1.36, 0.22, 0.06), (ox + 0.08, oy + 0.08, oz + 0.90),
        mats["bronze"], 0.01, rot=rot_mirror
    )
    attach(mirror_base_mount)

    # Khung đồng cổ bao viền gương (size 1.30m dài x 0.10m dày x 0.70m cao)
    mirror_frame = add_beveled_box(
        collection, f"{prefix}_MirrorFrame",
        (1.30, 0.10, 0.70), (ox + 0.08, oy + 0.08, oz + 1.26),
        mats["bronze"], 0.02, rot=rot_mirror
    )
    attach(mirror_frame)

    # Tấm Gương Tinh Thể Ngọc Lam (Cyan Crystal Mirror):
    # Dày 0.04m, rộng 1.16m, cao 0.58m.
    # Lắp ở mặt trước khung đồng: dời nhẹ theo pháp tuyến mặt gương về hướng (-X, -Y)
    # Với góc -45 độ, vector pháp tuyến mặt trước là (-1, -1, 0) / sqrt(2)
    offset_norm_dist = 0.045
    mir_ox = ox + 0.08 - offset_norm_dist * math.cos(math.radians(45))
    mir_oy = oy + 0.08 - offset_norm_dist * math.sin(math.radians(45))
    mirror_crystal = add_beveled_box(
        collection, f"{prefix}_CrystalMirror",
        (1.16, 0.035, 0.58),
        (mir_ox, mir_oy, oz + 1.26),
        mats["mirror"], 0.008, rot=rot_mirror
    )
    attach(mirror_crystal)

    # 4 Chấu móng vuốt đồng kẹp giữ tấm gương
    claw_offsets = [(-0.50, 0.22), (0.50, 0.22), (-0.50, -0.22), (0.50, -0.22)]
    for cl_x, cl_z in claw_offsets:
        # Tọa độ cục bộ xoay -45 độ
        loc_claw = Vector((cl_x, -offset_norm_dist - 0.01, cl_z))
        loc_claw.rotate(Euler((0, 0, math.radians(-45)), 'XYZ'))
        claw = add_beveled_box(
            collection, f"{prefix}_Claw_{cl_x}_{cl_z}",
            (0.045, 0.035, 0.07),
            (ox + 0.08 + loc_claw.x, oy + 0.08 + loc_claw.y, oz + 1.26 + loc_claw.z),
            mats["bronze"], 0.005, rot=rot_mirror
        )
        attach(claw)

    # ------------------------------------------
    # 4. NẮP ĐỈNH TRỤ PHẲNG LÀM BẬC NHẢY (Z = 1.65 .. 2.00m)
    # ------------------------------------------
    cornice_lower = add_beveled_box(collection, f"{prefix}_CorniceLower", (1.86, 1.86, 0.15), (ox, oy, oz + 1.725), mats["dark"], 0.02)
    attach(cornice_lower)

    roof_belt = add_beveled_box(collection, f"{prefix}_RoofBelt", (1.90, 1.90, 0.06), (ox, oy, oz + 1.81), mats["bronze"], 0.01)
    attach(roof_belt)

    roof_slab = add_beveled_box(collection, f"{prefix}_RoofSlab", (1.94, 1.94, 0.14), (ox, oy, oz + 1.91), mats["main"], 0.02)
    attach(roof_slab)

    roof_disc = add_beveled_box(collection, f"{prefix}_RoofDisc", (0.80, 0.80, 0.025), (ox, oy, oz + 1.985), mats["dark"], 0.005)
    attach(roof_disc)
    roof_gem = add_beveled_box(collection, f"{prefix}_RoofGem", (0.24, 0.24, 0.035), (ox, oy, oz + 1.995), mats["rune"], 0.005)
    attach(roof_gem)

    return parent_obj

# Tạo khối SW chính tại gốc tọa độ (0, 0, 0)
reflector_sw = build_reflector_block(col_reflector, "Reflector_SW", (0.0, 0.0, 0.0), rot_z=0.0)


# ==========================================
# 5. SÂN KHẤU, ĐÈN & CAMERA STUDIO CHUYÊN NGHIỆP
# ==========================================
col_stage = bpy.data.collections.new("StudioStage")
scene.collection.children.link(col_stage)

# Sàn sa mạc
floor_mat = bpy.data.materials.new(name="Mat_Floor_Desert")
floor_mat.use_nodes = True
floor_bsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
floor_bsdf.inputs["Base Color"].default_value = (0.76, 0.62, 0.42, 1.0)
floor_bsdf.inputs["Roughness"].default_value = 0.95

floor_obj = add_beveled_box(col_stage, "Floor_Desert", (40.0, 40.0, 0.2), (0.0, 0.0, -0.1), floor_mat, 0.0)

# Đèn Mặt trời sa mạc (Sun Key Light): Chiếu xiên tạo bóng ấm áp
sun_data = bpy.data.lights.new(name="Sun_Desert", type='SUN')
sun_data.energy = 5.2
sun_data.color = (1.0, 0.93, 0.82)
sun_obj = bpy.data.objects.new("Sun_Desert", sun_data)
col_stage.objects.link(sun_obj)
sun_obj.location = (10.0, -12.0, 16.0)
sun_obj.rotation_euler = Euler((math.radians(52), math.radians(14), math.radians(35)), 'XYZ')

# Đèn bầu trời xanh dịu phản chiếu bóng râm (Fill Sky Light)
fill_data = bpy.data.lights.new(name="Fill_Sky", type='AREA')
fill_data.energy = 220.0
fill_data.size = 14.0
fill_data.color = (0.75, 0.88, 1.0)
fill_obj = bpy.data.objects.new("Fill_Sky", fill_data)
col_stage.objects.link(fill_obj)
fill_obj.location = (-10.0, -10.0, 10.0)
fill_obj.rotation_euler = Euler((math.radians(45), 0, math.radians(-35)), 'XYZ')

# Đèn viền sau (Rim Light): Chiếu sáng mép cạnh kiến trúc
rim_data = bpy.data.lights.new(name="Rim_Light", type='AREA')
rim_data.energy = 340.0
rim_data.size = 10.0
rim_data.color = (1.0, 0.86, 0.65)
rim_obj = bpy.data.objects.new("Rim_Light", rim_data)
col_stage.objects.link(rim_obj)
rim_obj.location = (0.0, 12.0, 8.0)
rim_obj.rotation_euler = Euler((math.radians(-40), 0, math.radians(180)), 'XYZ')

# Camera Studio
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
# 6. LƯU .BLEND VÀ RENDER CÁC GÓC DUYỆT
# ==========================================
output_blend = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_reflector_block.blend"
output_renders_dir = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\renders"
os.makedirs(output_renders_dir, exist_ok=True)

# Cập nhật BSDF fallback để glTF nhận đúng màu
for mat_name, col in [
    ('Mat_Sandstone_Main', (0.80, 0.62, 0.38, 1.0)),
    ('Mat_Sandstone_Dark', (0.44, 0.30, 0.17, 1.0)),
    ('Mat_Ancient_Bronze', (0.68, 0.46, 0.22, 1.0)),
    ('Mat_Cyan_Mirror', (0.12, 0.86, 0.82, 1.0)),
    ('Mat_Runic_Turquoise', (0.18, 0.94, 0.86, 1.0)),
]:
    m = mats.get(mat_name.split('_')[1].lower())
    if m and m.node_tree:
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = col

bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print(f"[OK] Saved .blend to: {output_blend}")

# 1. Render Toàn cảnh Phối cảnh Isometric (Overview SW):
# Nhìn từ hướng Tây-Nam thấy rõ cổng mở, buồng phản xạ, tấm gương chéo 45 độ đón sáng và nóc phẳng
setup_camera(cam_obj, (-3.5, -3.8, 3.0), (0.0, 0.0, 1.15))
scene.render.filepath = os.path.join(output_renders_dir, "reflector_render_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered overview to {scene.render.filepath}")

# 2. Render Cận cảnh Buồng Gương Tinh Thể (Closeup Mirror Chamber):
# Nhìn thẳng vào buồng gương qua cổng Nam ở cao độ y = 1.35m, thấy rõ khung đồng, tấm gương ngọc lam và rãnh cổ tự dẫn sáng
setup_camera(cam_obj, (-0.3, -2.4, 1.35), (0.0, 0.0, 1.25))
scene.render.filepath = os.path.join(output_renders_dir, "reflector_render_closeup_mirror.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered closeup mirror to {scene.render.filepath}")

# 3. Render Mặt Lưng Đá Chặn Đạn (Back Wall Overview):
# Nhìn từ hướng Đông-Bắc (+X, +Y) để thấy hai vách lưng đá đặc dày 0.48m chặn đứng đạn súng
setup_camera(cam_obj, (3.5, 3.8, 3.0), (0.0, 0.0, 1.15))
scene.render.filepath = os.path.join(output_renders_dir, "reflector_render_backwall.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered backwall to {scene.render.filepath}")

# 4. Render Bộ đôi Mô phỏng Giải đố (Duo Puzzle: SW và ES phối hợp dội đạn):
# SW nhận đạn từ Nam (-Y) dội sang Tây (-X)
# ES đặt tại (-3.0, 0.0, 0.0) xoay 90 độ quanh Z nhận đạn từ Đông (+X) dội sang Nam (-Y)
reflector_es = build_reflector_block(col_stage, "Reflector_ES", (-3.0, 0.0, 0.0), rot_z=math.radians(90))

# Vẽ đường laser ngọc lam minh họa quỹ đạo phản xạ 90 độ
laser_mat = mats["rune"]
# Tia 1: Đi từ Nam vào cổng Nam của SW
beam1 = add_beveled_box(col_stage, "Laser_Beam_1", (0.05, 2.2, 0.05), (0.0, -1.1, 1.25), laser_mat, 0.0)
# Tia 2: Dội từ SW sang Tây vào cổng Đông của ES
beam2 = add_beveled_box(col_stage, "Laser_Beam_2", (3.0, 0.05, 0.05), (-1.5, 0.0, 1.25), laser_mat, 0.0)
# Tia 3: Dội từ ES sang Nam
beam3 = add_beveled_box(col_stage, "Laser_Beam_3", (0.05, 2.2, 0.05), (-3.0, -1.1, 1.25), laser_mat, 0.0)

setup_camera(cam_obj, (-1.5, -6.5, 4.2), (-1.5, -0.5, 1.20))
scene.render.filepath = os.path.join(output_renders_dir, "reflector_render_duo_puzzle.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered duo puzzle to {scene.render.filepath}")

# Xóa các object minh họa trong col_stage và lưu lại blend file chuẩn
for obj in list(col_stage.objects):
    if "Reflector_ES" in obj.name or "Laser_Beam" in obj.name:
        bpy.data.objects.remove(obj, do_unlink=True)

bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print("[REFLECTOR BLOCK BUILD & RENDER COMPLETE]")
