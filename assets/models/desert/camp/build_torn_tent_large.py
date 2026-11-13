"""
Script dựng Model 1: TornTentLarge (Lều Du Mục Lớn Sa Mạc) trong Blender 5.2.
Kích thước: 6.2m (rộng X) x 4.6m (sâu Y) x 4.2m (cao Z).
Thông thủy cửa lều >= 3.0m cho nhân vật Fox di chuyển.

Chi tiết:
- Mái bạt sọc du mục phong hóa: đỏ gạch terracotta, cam đất, trắng ngà.
- Hàng cờ đuôi nheo tam giác rủ xuống trước hiên.
- Khung gỗ xà nóc tròn chạm đầu, 4 cọc góc nghiêng, cọc cắm cát & dây néo thừng.
- Thảm cói dệt thô lót sàn có viền thổ cẩm đỏ cam.
- Vách bạt phong hóa hai bên và phía sau, rèm trước buộc gọn.
"""

import bpy
import bmesh
import math
import os
import mathutils
from mathutils import Vector, Euler, Matrix

# Khởi tạo scene trắng
bpy.ops.wm.read_factory_settings(use_empty=True)

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.film_transparent = False

# Ánh sáng môi trường sa mạc
world = bpy.data.worlds.new("DesertCampWorld")
scene.world = world
world.use_nodes = True
bg_node = world.node_tree.nodes.get("Background")
if bg_node:
    bg_node.inputs["Color"].default_value = (0.09, 0.08, 0.06, 1.0)
    bg_node.inputs["Strength"].default_value = 0.75

TEX_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\textures"

def create_materials():
    materials = {}
    
    # 1. Bạt sọc du mục
    mat_canvas_striped = bpy.data.materials.new(name="Mat_Nomad_Canvas_Striped")
    mat_canvas_striped.use_nodes = True
    bsdf_cs = mat_canvas_striped.node_tree.nodes.get("Principled BSDF")
    bsdf_cs.inputs["Roughness"].default_value = 0.92
    bsdf_cs.inputs["Metallic"].default_value = 0.0
    tex_cs = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_nomad_canvas_striped.png"))
    node_cs = mat_canvas_striped.node_tree.nodes.new('ShaderNodeTexImage')
    node_cs.image = tex_cs
    mat_canvas_striped.node_tree.links.new(node_cs.outputs['Color'], bsdf_cs.inputs['Base Color'])
    materials["canvas_striped"] = mat_canvas_striped

    # 2. Bạt trơn phong hóa
    mat_canvas_plain = bpy.data.materials.new(name="Mat_Nomad_Canvas_Plain")
    mat_canvas_plain.use_nodes = True
    bsdf_cp = mat_canvas_plain.node_tree.nodes.get("Principled BSDF")
    bsdf_cp.inputs["Roughness"].default_value = 0.94
    bsdf_cp.inputs["Metallic"].default_value = 0.0
    tex_cp = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_nomad_canvas_plain.png"))
    node_cp = mat_canvas_plain.node_tree.nodes.new('ShaderNodeTexImage')
    node_cp.image = tex_cp
    mat_canvas_plain.node_tree.links.new(node_cp.outputs['Color'], bsdf_cp.inputs['Base Color'])
    materials["canvas_plain"] = mat_canvas_plain

    # 3. Thảm cói lót sàn
    mat_straw = bpy.data.materials.new(name="Mat_Nomad_Straw_Mat")
    mat_straw.use_nodes = True
    bsdf_st = mat_straw.node_tree.nodes.get("Principled BSDF")
    bsdf_st.inputs["Roughness"].default_value = 0.90
    bsdf_st.inputs["Metallic"].default_value = 0.0
    tex_st = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_nomad_straw_mat.png"))
    node_st = mat_straw.node_tree.nodes.new('ShaderNodeTexImage')
    node_st.image = tex_st
    mat_straw.node_tree.links.new(node_st.outputs['Color'], bsdf_st.inputs['Base Color'])
    materials["straw_mat"] = mat_straw

    # 4. Gỗ sa mạc phong hóa
    mat_wood = bpy.data.materials.new(name="Mat_Desert_Wood")
    mat_wood.use_nodes = True
    bsdf_wd = mat_wood.node_tree.nodes.get("Principled BSDF")
    bsdf_wd.inputs["Roughness"].default_value = 0.85
    bsdf_wd.inputs["Metallic"].default_value = 0.0
    tex_wd = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_desert_wood.png"))
    node_wd = mat_wood.node_tree.nodes.new('ShaderNodeTexImage')
    node_wd.image = tex_wd
    mat_wood.node_tree.links.new(node_wd.outputs['Color'], bsdf_wd.inputs['Base Color'])
    materials["wood"] = mat_wood

    # 5. Dây thừng sa mạc
    mat_rope = bpy.data.materials.new(name="Mat_Desert_Rope")
    mat_rope.use_nodes = True
    bsdf_rp = mat_rope.node_tree.nodes.get("Principled BSDF")
    bsdf_rp.inputs["Base Color"].default_value = (0.76, 0.64, 0.45, 1.0)
    bsdf_rp.inputs["Roughness"].default_value = 0.96
    materials["rope"] = mat_rope

    # 6. Cờ tam giác rủ (Đỏ gạch & Trắng ngà)
    mat_pennant_red = bpy.data.materials.new(name="Mat_Pennant_Red")
    mat_pennant_red.use_nodes = True
    bsdf_pr = mat_pennant_red.node_tree.nodes.get("Principled BSDF")
    bsdf_pr.inputs["Base Color"].default_value = (0.78, 0.28, 0.20, 1.0)
    bsdf_pr.inputs["Roughness"].default_value = 0.88
    materials["pennant_red"] = mat_pennant_red

    mat_pennant_cream = bpy.data.materials.new(name="Mat_Pennant_Cream")
    mat_pennant_cream.use_nodes = True
    bsdf_pc = mat_pennant_cream.node_tree.nodes.get("Principled BSDF")
    bsdf_pc.inputs["Base Color"].default_value = (0.92, 0.88, 0.76, 1.0)
    bsdf_pc.inputs["Roughness"].default_value = 0.88
    materials["pennant_cream"] = mat_pennant_cream

    return materials

mats = create_materials()

# Collection chính
col_tent = bpy.data.collections.new("DesertTentLarge")
scene.collection.children.link(col_tent)

# Nền cát sa mạc mỏng hỗ trợ render
def create_ground_sand():
    mesh = bpy.data.meshes.new("GroundSand_Mesh")
    obj = bpy.data.objects.new("GroundSand", mesh)
    scene.collection.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=8, y_segments=8, size=8.0)
    bm.to_mesh(mesh)
    bm.free()
    
    mat_sand = bpy.data.materials.new("Mat_Sand_Ground")
    mat_sand.use_nodes = True
    bsdf = mat_sand.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.86, 0.74, 0.52, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.95
    obj.data.materials.append(mat_sand)
    obj.location.z = -0.01
    return obj

create_ground_sand()

# -------------------------------------------------------------
# 1. Thảm cói lót sàn (Straw Mat)
# -------------------------------------------------------------
def create_straw_mat(collection):
    mesh = bpy.data.meshes.new("TentStrawMat_Mesh")
    obj = bpy.data.objects.new("TentStrawMat", mesh)
    collection.objects.link(obj)

    # Khổ thảm: 5.6m x 4.4m x 0.04m, nằm ngay trên mặt cát tại Z = 0.02
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= 5.60
        v.co.y *= 4.40
        v.co.z *= 0.04
        v.co.z += 0.02
        v.co.y += 0.15  # Nhô nhẹ ra phía trước đón lối vào

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            # Map phẳng từ trên xuống
            u = (co.x / 5.60) + 0.5
            v = ((co.y - 0.15) / 4.40) + 0.5
            loop[uv_layer].uv = (u, v)

    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mats["straw_mat"])
    for p in obj.data.polygons:
        p.use_smooth = False
    return obj

create_straw_mat(col_tent)

# -------------------------------------------------------------
# 2. Bộ khung gỗ (Xà nóc, 4 cọc góc, xà ngang)
# -------------------------------------------------------------
def create_wooden_frame(collection):
    mesh = bpy.data.meshes.new("TentFrame_Mesh")
    obj = bpy.data.objects.new("TentFrame", mesh)
    collection.objects.link(obj)
    bm = bmesh.new()

    # (a) Xà nóc lớn (Ridge Pole): X từ -3.0m đến +3.0m, r = 0.14m tại Z = 4.15m, Y = 0.0m
    # Tạo hình trụ nằm ngang dọc trục X
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=12,
        radius1=0.14,
        radius2=0.14,
        depth=6.0
    )
    # Xoay 90 độ quanh Y để đặt dọc trục X
    rot_x_beam = Matrix.Rotation(math.radians(90), 4, 'Y')
    trans_x_beam = Matrix.Translation(Vector((0.0, 0.0, 4.15)))
    for v in bm.verts:
        v.co = trans_x_beam @ rot_x_beam @ v.co

    # Vát nhẹ 2 đầu xà nóc có ngấn khắc phong hóa du mục
    ring_caps = [-2.95, -2.85, 2.85, 2.95]
    for rx in ring_caps:
        bm_cap = bmesh.new()
        bmesh.ops.create_cone(
            bm_cap,
            cap_ends=True,
            cap_tris=False,
            segments=10,
            radius1=0.165,
            radius2=0.165,
            depth=0.06
        )
        t_cap = Matrix.Translation(Vector((rx, 0.0, 4.15))) @ rot_x_beam
        for v in bm_cap.verts:
            v.co = t_cap @ v.co
        for f in bm_cap.faces:
            bm.faces.new([bm.verts.new(v.co) for v in f.verts])
        bm_cap.free()

    # (b) 4 Cọc góc (Corner Posts): nghiêng nhẹ ra ngoài
    # Cửa lều cao 3.10m tại eave!
    # Tọa độ 4 góc: X = ±2.55m, Y = ±1.85m, cao từ Z=0 đến Z=3.15m
    corner_coords = [
        (-2.55, -1.85, "BackLeft", 0.05, -0.05),
        ( 2.55, -1.85, "BackRight", -0.05, -0.05),
        (-2.55,  1.85, "FrontLeft", 0.05, 0.05),
        ( 2.55,  1.85, "FrontRight", -0.05, 0.05)
    ]

    for cx, cy, name, tilt_x, tilt_y in corner_coords:
        bm_post = bmesh.new()
        bmesh.ops.create_cone(
            bm_post,
            cap_ends=True,
            cap_tris=False,
            segments=10,
            radius1=0.13,  # gốc to
            radius2=0.09,  # ngọn thon nhẹ
            depth=3.25
        )
        # Dịch tâm lên cao
        for v in bm_post.verts:
            v.co.z += 3.25 * 0.5
            v.co.x += (v.co.z / 3.25) * tilt_x
            v.co.y += (v.co.z / 3.25) * tilt_y
            v.co.x += cx
            v.co.y += cy

        # Gộp vào bm chính
        vert_map = {}
        for v in bm_post.verts:
            vert_map[v] = bm.verts.new(v.co)
        for f in bm_post.faces:
            bm.faces.new([vert_map[v] for v in f.verts])
        bm_post.free()

    # (c) Xà ngang sườn (Side Eave Beams): nối cọc trước và cọc sau ở Z = 3.10m
    for sx in [-2.55, 2.55]:
        bm_side = bmesh.new()
        bmesh.ops.create_cone(
            bm_side,
            cap_ends=True,
            cap_tris=False,
            segments=8,
            radius1=0.08,
            radius2=0.08,
            depth=3.90
        )
        rot_side = Matrix.Rotation(math.radians(90), 4, 'X')
        t_side = Matrix.Translation(Vector((sx, 0.0, 3.10)))
        for v in bm_side.verts:
            v.co = t_side @ rot_side @ v.co
        vert_map = {}
        for v in bm_side.verts:
            vert_map[v] = bm.verts.new(v.co)
        for f in bm_side.faces:
            bm.faces.new([vert_map[v] for v in f.verts])
        bm_side.free()

    # (d) Hai kèo chống xéo (A-Frame Rafters) đỡ xà nóc từ cọc góc
    rafter_pairs = [
        ((-2.55, 0.0, 3.10), (0.0, 0.0, 4.15)),
        (( 2.55, 0.0, 3.10), (0.0, 0.0, 4.15))
    ]
    for p1, p2 in rafter_pairs:
        v1 = Vector(p1)
        v2 = Vector(p2)
        diff = v2 - v1
        dist = diff.length
        mid = (v1 + v2) * 0.5
        quat = Vector((0, 0, 1)).rotation_difference(diff.normalized())

        bm_raf = bmesh.new()
        bmesh.ops.create_cone(
            bm_raf,
            cap_ends=True,
            cap_tris=False,
            segments=8,
            radius1=0.075,
            radius2=0.075,
            depth=dist
        )
        mat_trans = Matrix.Translation(mid) @ quat.to_matrix().to_4x4()
        for v in bm_raf.verts:
            v.co = mat_trans @ v.co
        vert_map = {}
        for v in bm_raf.verts:
            vert_map[v] = bm.verts.new(v.co)
        for f in bm_raf.faces:
            bm.faces.new([vert_map[v] for v in f.verts])
        bm_raf.free()

    # UV Mapping cho bộ khung gỗ
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            # Triplanar cylindrical UV projection
            u = (co.x + co.y) * 0.5
            v = co.z * 0.6
            loop[uv_layer].uv = (u, v)

    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mats["wood"])
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj

create_wooden_frame(col_tent)

# -------------------------------------------------------------
# 3. Dây néo thừng và cọc cắm cát (Ropes & Sand Stakes)
# -------------------------------------------------------------
def create_ropes_and_stakes(collection):
    # (a) Cọc cát: 4 cọc gỗ cắm nghiêng vào cát ở 4 góc xa
    mesh_stakes = bpy.data.meshes.new("TentStakes_Mesh")
    obj_stakes = bpy.data.objects.new("TentStakes", mesh_stakes)
    collection.objects.link(obj_stakes)
    bm_s = bmesh.new()

    stakes_data = [
        (-3.75, -2.75, 25, -25),
        ( 3.75, -2.75, -25, -25),
        (-3.75,  2.75, 25, 25),
        ( 3.75,  2.75, -25, 25)
    ]

    for sx, sy, rot_x_deg, rot_y_deg in stakes_data:
        bm_st = bmesh.new()
        bmesh.ops.create_cone(
            bm_st,
            cap_ends=True,
            cap_tris=False,
            segments=8,
            radius1=0.065,
            radius2=0.045,
            depth=0.85
        )
        rot_mat = Euler((math.radians(rot_x_deg), math.radians(rot_y_deg), 0), 'XYZ').to_matrix().to_4x4()
        t_mat = Matrix.Translation(Vector((sx, sy, 0.30))) @ rot_mat
        for v in bm_st.verts:
            v.co = t_mat @ v.co
        vert_map = {}
        for v in bm_st.verts:
            vert_map[v] = bm_s.verts.new(v.co)
        for f in bm_st.faces:
            bm_s.faces.new([vert_map[v] for v in f.verts])
        bm_st.free()

    uv_layer_s = bm_s.loops.layers.uv.new("UVMap")
    for face in bm_s.faces:
        for loop in face.loops:
            co = loop.vert.co
            loop[uv_layer_s].uv = (co.x * 0.5, co.z * 0.5)

    bm_s.to_mesh(mesh_stakes)
    bm_s.free()
    obj_stakes.data.materials.append(mats["wood"])

    # (b) Dây néo thừng: Nối từ cọc góc (Z=3.10) xuống đỉnh cọc cát (Z=0.45)
    mesh_ropes = bpy.data.meshes.new("TentRopes_Mesh")
    obj_ropes = bpy.data.objects.new("TentRopes", mesh_ropes)
    collection.objects.link(obj_ropes)
    bm_r = bmesh.new()

    rope_pairs = [
        ((-2.55, -1.85, 3.10), (-3.75, -2.75, 0.45)),
        (( 2.55, -1.85, 3.10), ( 3.75, -2.75, 0.45)),
        ((-2.55,  1.85, 3.10), (-3.75,  2.75, 0.45)),
        (( 2.55,  1.85, 3.10), ( 3.75,  2.75, 0.45)),
        # Thêm 2 dây néo đầu xà nóc xuống cát hai đầu
        ((-2.85, 0.0, 4.15), (-4.20, 0.0, 0.35)),
        (( 2.85, 0.0, 4.15), ( 4.20, 0.0, 0.35))
    ]

    for p1, p2 in rope_pairs:
        v1 = Vector(p1)
        v2 = Vector(p2)
        diff = v2 - v1
        dist = diff.length
        mid = (v1 + v2) * 0.5
        quat = Vector((0, 0, 1)).rotation_difference(diff.normalized())

        bm_seg = bmesh.new()
        bmesh.ops.create_cone(
            bm_seg,
            cap_ends=True,
            cap_tris=False,
            segments=6,
            radius1=0.022,
            radius2=0.022,
            depth=dist
        )
        mat_trans = Matrix.Translation(mid) @ quat.to_matrix().to_4x4()
        for v in bm_seg.verts:
            v.co = mat_trans @ v.co
        vert_map = {}
        for v in bm_seg.verts:
            vert_map[v] = bm_r.verts.new(v.co)
        for f in bm_seg.faces:
            bm_r.faces.new([vert_map[v] for v in f.verts])
        bm_seg.free()

    bm_r.to_mesh(mesh_ropes)
    bm_r.free()
    obj_ropes.data.materials.append(mats["rope"])

create_ropes_and_stakes(col_tent)

# -------------------------------------------------------------
# 4. Mái bạt sọc du mục (Striped Nomad Canopy)
# -------------------------------------------------------------
def create_canopy_roof(collection):
    mesh = bpy.data.meshes.new("TentCanopy_Mesh")
    obj = bpy.data.objects.new("TentCanopy", mesh)
    collection.objects.link(obj)

    bm = bmesh.new()

    # Tạo lưới phân đoạn bạt mái để mô phỏng độ võng và nếp gợn tự nhiên
    # X từ -2.75m đến +2.75m (rộng 5.5m)
    # Y từ -1.95m (sau) qua 0.0m (nóc Z=4.20) tới +1.95m (trước Z=3.15)
    # Số bước lưới: X 16 đoạn, Y mỗi bên dốc 8 đoạn -> tổng 16x16
    x_steps = 16
    y_steps_half = 8
    
    xs = [-2.75 + i * (5.50 / x_steps) for i in range(x_steps + 1)]

    # Hàm tính độ cao Z theo Y và độ võng (catenary sag)
    def get_canopy_pos(x, y):
        # Y từ 0 (nóc) tới 1.95 (trước) hoặc -1.95 (sau)
        t = abs(y) / 1.95
        # Độ dốc từ 4.22m (ôm trên xà nóc 4.15) xuống 3.15m tại mép mái
        z_base = 4.22 - t * (4.22 - 3.15)
        # Độ võng vải bạt (sagging): võng sâu nhất ở giữa sườn (t ~ 0.5)
        sag = math.sin(t * math.pi) * 0.065
        # Nếp gợn lượn sóng nhỏ của vải dệt
        wave = math.sin(x * 4.5) * 0.015 * math.cos(t * math.pi * 0.5)
        z = z_base - sag + wave
        return Vector((x, y, z))

    # Tạo lưới điểm đỉnh cho 2 mái (Mái trước Y >= 0 và Mái sau Y <= 0)
    # Tạo tổng cộng (2 * y_steps_half + 1) hàng theo Y
    y_all = []
    for j in range(-y_steps_half, y_steps_half + 1):
        y_val = (j / y_steps_half) * 1.95
        y_all.append(y_val)

    grid_verts = []
    for j_idx, y_val in enumerate(y_all):
        row = []
        for i_idx, x_val in enumerate(xs):
            pt = get_canopy_pos(x_val, y_val)
            v = bm.verts.new(pt)
            row.append(v)
        grid_verts.append(row)

    bm.verts.ensure_lookup_table()

    # Nối mặt quad
    for j in range(len(y_all) - 1):
        for i in range(x_steps):
            v0 = grid_verts[j][i]
            v1 = grid_verts[j][i + 1]
            v2 = grid_verts[j + 1][i + 1]
            v3 = grid_verts[j + 1][i]
            bm.faces.new([v0, v1, v2, v3])

    # UV Mapping cho bạt sọc:
    # U chạy dọc theo chiều rộng X (từ -2.75 đến 2.75) ứng với các dải sọc
    # V chạy từ mép sau (0.0) lên nóc (0.5) rồi xuống mép trước (1.0)
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            u = ((co.x / 5.50) + 0.5) * 2.0  # Lặp sọc 2 lần đều màu
            # V từ mép sau (-1.95) đến mép trước (+1.95)
            v = (co.y / 3.90) + 0.5
            loop[uv_layer].uv = (u, v)

    # Thêm độ dày bạt vải bằng Solidify modifier
    bm.to_mesh(mesh)
    bm.free()

    obj.data.materials.append(mats["canvas_striped"])

    mod_solid = obj.modifiers.new("CanvasThickness", 'SOLIDIFY')
    mod_solid.thickness = 0.025
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier="CanvasThickness")

    for p in obj.data.polygons:
        p.use_smooth = True

    return obj

create_canopy_roof(col_tent)

# -------------------------------------------------------------
# 5. Hàng cờ đuôi nheo tam giác rủ (Front Hanging Pennants)
# -------------------------------------------------------------
def create_front_pennants(collection):
    mesh = bpy.data.meshes.new("TentPennants_Mesh")
    obj = bpy.data.objects.new("TentPennants", mesh)
    collection.objects.link(obj)

    # Đặt hàng cờ tam giác chạy dọc theo mép mái trước (Y = 1.95m, Z = 3.15m)
    # Gồm 8 lá cờ tam giác xen kẽ màu đỏ gạch và trắng ngà
    num_pennants = 8
    width_total = 5.20
    p_w = width_total / num_pennants
    p_len = 0.55  # Chiều dài rủ xuống

    bm = bmesh.new()

    for idx in range(num_pennants):
        x_left = -2.60 + idx * p_w
        x_right = x_left + p_w
        x_mid = (x_left + x_right) * 0.5

        # Đỉnh trên trái, đỉnh trên phải, đỉnh nhọn tam giác dưới
        # Độ võng nhẹ theo gió
        wind_offset = math.sin(idx * 1.2) * 0.04
        v_top_l = bm.verts.new(Vector((x_left + 0.03,  1.95, 3.14)))
        v_top_r = bm.verts.new(Vector((x_right - 0.03, 1.95, 3.14)))
        v_bottom = bm.verts.new(Vector((x_mid, 1.95 + wind_offset, 3.14 - p_len)))

        face = bm.faces.new([v_top_l, v_top_r, v_bottom])
        # Gán material index: xen kẽ 0 (red) và 1 (cream)
        face.material_index = 0 if (idx % 2 == 0) else 1

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        for loop in face.loops:
            loop[uv_layer].uv = (loop.vert.co.x * 0.5, loop.vert.co.z * 0.5)

    bm.to_mesh(mesh)
    bm.free()

    obj.data.materials.append(mats["pennant_red"])
    obj.data.materials.append(mats["pennant_cream"])

    # Solidify mỏng cho cờ
    mod_solid = obj.modifiers.new("PennantThickness", 'SOLIDIFY')
    mod_solid.thickness = 0.008
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier="PennantThickness")

    for p in obj.data.polygons:
        p.use_smooth = True

    return obj

create_front_pennants(col_tent)

# -------------------------------------------------------------
# 6. Vách bạt phong hóa (Side & Back Walls) và Rèm Trước Tụ Buộc
# -------------------------------------------------------------
def create_tent_walls(collection):
    mesh = bpy.data.meshes.new("TentWalls_Mesh")
    obj = bpy.data.objects.new("TentWalls", mesh)
    collection.objects.link(obj)

    bm = bmesh.new()

    # (a) Vách sau (Back Wall): X từ -2.60m đến +2.60m, Y = -1.90m, Z từ 0.05m đến 3.15m
    # Chia 8 phân đoạn X
    b_steps = 8
    xs_b = [-2.60 + i * (5.20 / b_steps) for i in range(b_steps + 1)]
    zs_b = [0.05, 1.0, 2.0, 3.15]
    
    verts_b = []
    for z in zs_b:
        row = []
        for x in xs_b:
            # Gợn vải mềm
            ripple = math.sin(x * 3.0) * 0.035 * (1.0 - z / 3.15)
            row.append(bm.verts.new(Vector((x, -1.90 + ripple, z))))
        verts_b.append(row)

    for j in range(len(zs_b) - 1):
        for i in range(b_steps):
            bm.faces.new([
                verts_b[j][i],
                verts_b[j][i + 1],
                verts_b[j + 1][i + 1],
                verts_b[j + 1][i]
            ])

    # (b) Vách hông trái (Left Wall): X = -2.60m, Y từ -1.85m đến +1.85m, Z từ 0.05m đến 3.15m
    y_steps = 6
    ys_w = [-1.85 + i * (3.70 / y_steps) for i in range(y_steps + 1)]
    verts_l = []
    for z in zs_b:
        row = []
        for y in ys_w:
            ripple = math.sin(y * 2.8) * 0.03 * (1.0 - z / 3.15)
            row.append(bm.verts.new(Vector((-2.60 + ripple, y, z))))
        verts_l.append(row)

    for j in range(len(zs_b) - 1):
        for i in range(y_steps):
            bm.faces.new([
                verts_l[j][i],
                verts_l[j][i + 1],
                verts_l[j + 1][i + 1],
                verts_l[j + 1][i]
            ])

    # (c) Vách hông phải (Right Wall): X = +2.60m, Y từ -1.85m đến +1.85m, Z từ 0.05m đến 3.15m
    verts_r = []
    for z in zs_b:
        row = []
        for y in ys_w:
            ripple = math.sin(y * 2.8) * 0.03 * (1.0 - z / 3.15)
            row.append(bm.verts.new(Vector(( 2.60 + ripple, y, z))))
        verts_r.append(row)

    for j in range(len(zs_b) - 1):
        for i in range(y_steps):
            bm.faces.new([
                verts_r[j][i],
                verts_r[j][i + 1],
                verts_r[j + 1][i + 1],
                verts_r[j + 1][i]
            ])

    # (d) Rèm cửa trước thu gọn hai bên (Gathered Entrance Curtains)
    # Để lối vào chính giữa rộng thoáng (X từ -2.0m đến +2.0m)
    # Hai bên mép X=-2.60 đến -2.0m và X=+2.0m đến +2.60m có dải bạt buông rủ được bó thắt lưng
    for side_x, sign in [(-2.30, -1), (2.30, 1)]:
        c_verts = []
        c_zs = [0.08, 1.20, 2.20, 3.15]
        for z in c_zs:
            # Thắt eo ở Z = 1.20
            tuck = 0.15 if z == 1.20 else 0.32
            v_in = bm.verts.new(Vector((side_x - sign * tuck, 1.90, z)))
            v_out = bm.verts.new(Vector((side_x + sign * tuck, 1.90, z)))
            c_verts.append((v_in, v_out))

        for j in range(len(c_zs) - 1):
            v0_in, v0_out = c_verts[j]
            v1_in, v1_out = c_verts[j + 1]
            bm.faces.new([v0_in, v0_out, v1_out, v1_in])

    # UV Mapping cho vách
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        norm = face.normal
        for loop in face.loops:
            co = loop.vert.co
            if abs(norm.x) > abs(norm.y):
                u = co.y * 0.4
            else:
                u = co.x * 0.4
            v = co.z * 0.4
            loop[uv_layer].uv = (u, v)

    bm.to_mesh(mesh)
    bm.free()

    obj.data.materials.append(mats["canvas_plain"])

    mod_solid = obj.modifiers.new("WallThickness", 'SOLIDIFY')
    mod_solid.thickness = 0.02
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier="WallThickness")

    for p in obj.data.polygons:
        p.use_smooth = True

    return obj

create_tent_walls(col_tent)

# -------------------------------------------------------------
# 7. Đèn chiếu sáng Sa mạc
# -------------------------------------------------------------
# Đèn mặt trời sa mạc rực rỡ, góc chiếu làm nổi bật nếp bạt và vân gỗ
lamp_sun = bpy.data.lights.new(name="DesertSun", type='SUN')
lamp_sun.color = (1.0, 0.94, 0.85)
lamp_sun.energy = 5.0
lamp_sun.angle = math.radians(5.0)
obj_sun = bpy.data.objects.new("DesertSun", lamp_sun)
scene.collection.objects.link(obj_sun)
# Chiếu từ trên cao phía trước-trái xuống
obj_sun.rotation_euler = Euler((math.radians(50), math.radians(18), math.radians(-40)), 'XYZ')

# Đèn bầu trời hắt sáng xanh nhạt sa mạc
lamp_sky = bpy.data.lights.new(name="SkyFill", type='SUN')
lamp_sky.color = (0.70, 0.82, 0.96)
lamp_sky.energy = 1.2
obj_sky = bpy.data.objects.new("SkyFill", lamp_sky)
scene.collection.objects.link(obj_sky)
obj_sky.rotation_euler = Euler((math.radians(-35), math.radians(10), math.radians(140)), 'XYZ')

# Đèn hắt ấm bên trong lòng lều (tạo chiều sâu không bị đen ngòm)
lamp_interior = bpy.data.lights.new(name="TentInteriorWarmth", type='POINT')
lamp_interior.color = (1.0, 0.72, 0.45)
lamp_interior.energy = 60.0
lamp_interior.shadow_soft_size = 0.5
obj_interior = bpy.data.objects.new("TentInteriorWarmth", lamp_interior)
scene.collection.objects.link(obj_interior)
obj_interior.location = Vector((0.0, -0.3, 2.4))

# -------------------------------------------------------------
# 8. Thiết lập Camera & Render 3 góc nhìn
# -------------------------------------------------------------
cam = bpy.data.cameras.new("RenderCamera")
cam.lens = 42.0
cam_obj = bpy.data.objects.new("RenderCamera", cam)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

def setup_camera(cam_obj, eye_pos, target_pos):
    cam_obj.location = eye_pos
    direction = Vector(target_pos) - Vector(eye_pos)
    rot_quat = direction.to_track_quat('-Z', 'Y')
    cam_obj.rotation_mode = 'QUATERNION'
    cam_obj.rotation_quaternion = rot_quat

output_dir = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp"
output_renders_dir = os.path.join(output_dir, "renders")
os.makedirs(output_renders_dir, exist_ok=True)
output_blend = os.path.join(output_dir, "desert_tent_large.blend")

# 1. Render Toàn cảnh Isometric 3/4 (Overview)
# Nhìn từ góc cao phía trước-phải: thấy rõ mái bạt sọc, cờ rủ, khung gỗ, dây thừng, thảm cói
setup_camera(cam_obj, (7.2, 7.5, 5.2), (0.0, 0.2, 1.8))
scene.render.filepath = os.path.join(output_renders_dir, "tent_large_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered overview to {scene.render.filepath}")

# 2. Render Cận cảnh Mái hiên, Cờ đuôi nheo & Thảm cói thổ cẩm (Closeup)
setup_camera(cam_obj, (2.6, 4.8, 2.4), (0.0, 1.2, 1.6))
scene.render.filepath = os.path.join(output_renders_dir, "tent_large_closeup.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered closeup to {scene.render.filepath}")

# 3. Render Phối cảnh Tầm mắt nhân vật nhìn thẳng vào cửa lều (Eye Level Perspective)
# Thể hiện chiều cao thông thủy cửa lều >= 3.0m thoáng đãng
setup_camera(cam_obj, (0.0, 7.5, 1.65), (0.0, 0.0, 2.0))
scene.render.filepath = os.path.join(output_renders_dir, "tent_large_eye_level.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered eye level to {scene.render.filepath}")

# Lưu file .blend
bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print(f"[OK] Saved Blender project to {output_blend}")
