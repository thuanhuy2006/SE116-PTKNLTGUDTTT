"""
Script xây dựng mô hình 3D cho BlowableSandPile (Đụn cát sa mạc phong tỏa đường trượt) bằng Blender 5.2.
Thiết kế đỉnh cao:
- Cồn cát lưỡi liềm (Barchan Crescent Dune) với sống lưng (Crest Ridge) uốn lượn sắc sảo:
  + Sườn đón gió thoai thoải (-Y) có gợn sóng cát (ripples) đón nắng.
  + Sườn khuất gió dốc đứng (+Y) đổ bóng sâu tự nhiên.
  + Đáy phẳng hoàn chỉnh (Z = 0) tiếp xúc khít khao với mặt sàn sa thạch.
- Cổ vật sa mạc: Bình gốm đất nung Terracotta hai quai cổ đại (Ancient Amphora) nằm nghiêng 38 độ
  trên sườn đón gió, cổ bình và quai gốm nổi bật đón nắng.
- 3 tảng đá sa thạch phong hóa góc cạnh nửa chìm nửa nổi tại các mép chân cồn cát.
- 6 khối mây cát thể tích 3D (Volumetric Sand Puffs) nở rộ cuộn trôn ốc trong luồng lốc xoáy.
- Hệ xương Armature Rig chuẩn xác:
  + Dune_Body neo cố định Location = (0, 0, 0) trên mặt sàn, Scale Y cục bộ (trục Z thế giới)
    ép phẳng cồn cát sát sàn ở F22 (Scale Y = 0.015) mà không bị nhấc bổng hay hở đáy.
- Diễn hoạt 'blow_away' 36 khung hình mượt mà, đậm chất anime/stylized.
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
    bg_node.inputs["Strength"].default_value = 0.45


# ==========================================
# 2. VẬT LIỆU PBR SA MẠC (TEXTURES CHÂN THỰC)
# ==========================================
TEX_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\textures"

def create_materials():
    materials = {}

    tex_sand_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_dune_sand.png"))
    tex_rock_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_dark.png"))

    # 1. Mat_Dune_Sand (Cát sa mạc vàng cam ấm áp có hạt & gợn sóng gió)
    mat_sand = bpy.data.materials.new(name="Mat_Dune_Sand")
    mat_sand.use_nodes = True
    nodes_s = mat_sand.node_tree.nodes
    links_s = mat_sand.node_tree.links
    bsdf_s = nodes_s.get("Principled BSDF")
    bsdf_s.inputs["Roughness"].default_value = 0.90
    bsdf_s.inputs["Metallic"].default_value = 0.0
    tex_node_s = nodes_s.new('ShaderNodeTexImage')
    tex_node_s.image = tex_sand_img
    links_s.new(tex_node_s.outputs['Color'], bsdf_s.inputs['Base Color'])
    materials["sand"] = mat_sand

    # 2. Mat_Sand_Puff (Mây cát bồng bềnh)
    mat_puff = bpy.data.materials.new(name="Mat_Sand_Puff")
    mat_puff.use_nodes = True
    nodes_p = mat_puff.node_tree.nodes
    bsdf_p = nodes_p.get("Principled BSDF")
    bsdf_p.inputs["Base Color"].default_value = (0.95, 0.78, 0.52, 1.0)
    bsdf_p.inputs["Roughness"].default_value = 0.82
    materials["puff"] = mat_puff

    # 3. Mat_Desert_Rock (Đá sa thạch phong hóa nâu sẫm)
    mat_rock = bpy.data.materials.new(name="Mat_Desert_Rock")
    mat_rock.use_nodes = True
    nodes_r = mat_rock.node_tree.nodes
    links_r = mat_rock.node_tree.links
    bsdf_r = nodes_r.get("Principled BSDF")
    bsdf_r.inputs["Roughness"].default_value = 0.92
    tex_node_r = nodes_r.new('ShaderNodeTexImage')
    tex_node_r.image = tex_rock_img
    links_r.new(tex_node_r.outputs['Color'], bsdf_r.inputs['Base Color'])
    materials["rock"] = mat_rock

    # 4. Mat_Ancient_Pottery (Bình gốm đất nung Terracotta đỏ cam)
    mat_pot = bpy.data.materials.new(name="Mat_Ancient_Pottery")
    mat_pot.use_nodes = True
    nodes_pt = mat_pot.node_tree.nodes
    bsdf_pt = nodes_pt.get("Principled BSDF")
    bsdf_pt.inputs["Base Color"].default_value = (0.76, 0.28, 0.12, 1.0)
    bsdf_pt.inputs["Roughness"].default_value = 0.68
    materials["pottery"] = mat_pot

    return materials

mats = create_materials()

col_sandpile = bpy.data.collections.new("BlowableSandPile")
scene.collection.children.link(col_sandpile)


# ==========================================
# 3. KHỞI TẠO ARMATURE RIG
# ==========================================
arm_data = bpy.data.armatures.new("Armature_SandPile")
arm_obj = bpy.data.objects.new("SandPile_Rig", arm_data)
col_sandpile.objects.link(arm_obj)
bpy.context.view_layer.objects.active = arm_obj
arm_obj.select_set(True)

bpy.ops.object.mode_set(mode='EDIT')
edit_bones = arm_data.edit_bones

# 1. Root
b_root = edit_bones.new("Root")
b_root.head = (0.0, 0.0, 0.0)
b_root.tail = (0.0, 0.0, 0.2)

# 2. Xương thân đụn cát: Head tại Z=0, Tail tại Z=0.84
# Trục Y cục bộ của bone là chiều cao (World Z)
b_dune = edit_bones.new("Dune_Body")
b_dune.head = (0.0, 0.0, 0.0)
b_dune.tail = (0.0, 0.0, 0.84)
b_dune.parent = b_root

# 3. 6 xương cho 6 khối mây cát thể tích (Puffs)
puff_configs = [
    ("Puff_North", (0.05, 0.35, 0.65), (0.10, 0.55, 0.95)),
    ("Puff_NE",    (0.35, 0.20, 0.55), (0.60, 0.35, 0.80)),
    ("Puff_NW",   (-0.35, 0.15, 0.50), (-0.60, 0.30, 0.75)),
    ("Puff_South", (0.00, -0.30, 0.40), (0.00, -0.50, 0.65)),
    ("Puff_SE",    (0.32, -0.20, 0.35), (0.55, -0.35, 0.60)),
    ("Puff_SW",   (-0.30, -0.20, 0.35), (-0.50, -0.35, 0.60)),
]
for name, head, tail in puff_configs:
    bp = edit_bones.new(name)
    bp.head = head
    bp.tail = tail
    bp.parent = b_root

# 4. Xương bình gốm và đá
b_pot = edit_bones.new("Bone_Amphora")
b_pot.head = (0.28, -0.28, 0.28)
b_pot.tail = (0.35, -0.35, 0.52)
b_pot.parent = b_root

b_rock = edit_bones.new("Bone_Rocks")
b_rock.head = (-0.72, -0.42, 0.08)
b_rock.tail = (-0.82, -0.50, 0.18)
b_rock.parent = b_root

bpy.ops.object.mode_set(mode='OBJECT')


# ==========================================
# 4. TẠO HÌNH CỒN CÁT LƯỠI LIỀM CÓ SỐNG LƯNG (BARCHAN DUNE)
# ==========================================
def create_crescent_barchan_dune(collection, materials, arm_obj):
    bm = bmesh.new()

    # 9 mặt cắt ngang từ Tây (-X) sang Đông (+X)
    x_slices = [-0.95, -0.75, -0.50, -0.25, 0.00, 0.25, 0.50, 0.75, 0.95]
    grid = []
    for xi in x_slices:
        w = max(0.0, 1.0 - (xi / 1.05)**2)
        # Đường sống lưng cồn cát (Crest ridge curve)
        y_crest = 0.14 + 0.12 * math.sin(xi * 1.8)
        z_crest = 0.84 * (w ** 0.65)
        sqrt_w = math.sqrt(w + 1e-4)

        # 6 điểm trên mỗi mặt cắt: Sườn đón gió (-Y) lên Crest rồi đổ dốc xuống sườn khuất gió (+Y)
        row = [
            bm.verts.new((xi, -1.05 * sqrt_w, 0.0)), # Chân đón gió
            bm.verts.new((xi, -0.72 * sqrt_w, z_crest * 0.28 + 0.025 * math.sin(xi * 8.0))), # Gợn sóng 1
            bm.verts.new((xi, -0.35 * sqrt_w, z_crest * 0.65 + 0.015 * math.cos(xi * 10.0))), # Gợn sóng 2
            bm.verts.new((xi, y_crest, z_crest)), # SỐNG LƯNG CỒN CÁT (CREST RIDGE)
            bm.verts.new((xi, y_crest + 0.35 * sqrt_w, z_crest * 0.32)), # Sườn dốc khuất gió
            bm.verts.new((xi, y_crest + 0.68 * sqrt_w, 0.0)), # Chân khuất gió
        ]
        grid.append(row)

    # Nối mặt lưới quad
    for i in range(len(x_slices) - 1):
        for j in range(5):
            bm.faces.new([grid[i][j], grid[i+1][j], grid[i+1][j+1], grid[i][j+1]])

    # Đáy phẳng hoàn chỉnh tại Z = 0
    center_bot = bm.verts.new((0.0, 0.0, 0.0))
    # Nối viền chu vi đáy với center_bot
    # Viền Nam (j=0)
    for i in range(len(x_slices) - 1):
        bm.faces.new([grid[i+1][0], grid[i][0], center_bot])
    # Viền Bắc (j=5)
    for i in range(len(x_slices) - 1):
        bm.faces.new([grid[i][5], grid[i+1][5], center_bot])
    # Hai đầu sừng Đông / Tây
    bm.faces.new([grid[0][0], grid[0][5], center_bot])
    bm.faces.new([grid[-1][5], grid[-1][0], center_bot])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new("Mesh_BarchanDune")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Barchan_SandDune", mesh)
    collection.objects.link(obj)
    obj.data.materials.append(materials["sand"])

    sub_mod = obj.modifiers.new("Subsurf", 'SUBSURF')
    sub_mod.levels = 1
    sub_mod.render_levels = 1

    vg_body = obj.vertex_groups.new(name="Dune_Body")
    vg_body.add([v.index for v in mesh.vertices], 1.0, 'REPLACE')

    arm_mod = obj.modifiers.new("Armature", 'ARMATURE')
    arm_mod.object = arm_obj

    return obj

dune_obj = create_crescent_barchan_dune(col_sandpile, mats, arm_obj)


# ==========================================
# 5. TẠO CÁC KHỐI MÂY CÁT THỂ TÍCH (VOLUMETRIC PUFFS)
# ==========================================
def create_sand_puff(collection, name, loc, scale_mult, bone_name, material, arm_obj):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.18)
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.13, matrix=Matrix.Translation(Vector((-0.10, 0.04, 0.05))))
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.12, matrix=Matrix.Translation(Vector((0.11, -0.03, -0.03))))

    for v in bm.verts:
        v.co.x *= scale_mult[0]
        v.co.y *= scale_mult[1]
        v.co.z *= scale_mult[2]

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(f"Mesh_{name}")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = loc
    obj.data.materials.append(material)

    vg = obj.vertex_groups.new(name=bone_name)
    vg.add([v.index for v in mesh.vertices], 1.0, 'REPLACE')

    arm_mod = obj.modifiers.new("Armature", 'ARMATURE')
    arm_mod.object = arm_obj

    return obj

puff_scales = [(1.1, 1.0, 1.1), (1.0, 1.1, 1.0), (1.0, 1.0, 1.1), (1.1, 1.1, 0.9), (1.0, 1.0, 1.0), (1.0, 1.0, 1.0)]
for i, (name, head, tail) in enumerate(puff_configs):
    create_sand_puff(col_sandpile, f"SandPuff_{i}", head, puff_scales[i], name, mats["puff"], arm_obj)


# ==========================================
# 6. TẠO BÌNH GỐM TERRACOTTA VÀ ĐÁ SA MẠC
# ==========================================
def create_amphora(collection, materials, arm_obj):
    """Bình gốm đất nung cổ đại hai quai (h = 0.28m) nổi bật đón nắng trên sườn cát."""
    bm = bmesh.new()

    profile = [
        (0.00, 0.04),
        (0.06, 0.10),
        (0.14, 0.11),
        (0.20, 0.08),
        (0.24, 0.05),
        (0.28, 0.065),
    ]
    n_seg = 12
    rings = []
    for z, r in profile:
        row = []
        for i in range(n_seg):
            ang = 2.0 * math.pi * i / n_seg
            x = r * math.cos(ang)
            y = r * math.sin(ang)
            row.append(bm.verts.new((x, y, z)))
        rings.append(row)

    for r in range(len(rings) - 1):
        for i in range(n_seg):
            ni = (i + 1) % n_seg
            bm.faces.new([rings[r][i], rings[r][ni], rings[r+1][ni], rings[r+1][i]])

    for sign in [-1.0, 1.0]:
        h_pts = [
            (sign * 0.08, 0.0, 0.09),
            (sign * 0.12, 0.0, 0.14),
            (sign * 0.11, 0.0, 0.20),
            (sign * 0.06, 0.0, 0.23),
        ]
        va, vb = [], []
        for hx, hy, hz in h_pts:
            va.append(bm.verts.new((hx, hy - 0.012, hz)))
            vb.append(bm.verts.new((hx, hy + 0.012, hz)))
        for k in range(len(h_pts) - 1):
            bm.faces.new([va[k], va[k+1], vb[k+1], vb[k]])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new("Mesh_Amphora")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Ancient_Amphora", mesh)
    collection.objects.link(obj)
    # Đặt tự nhiên đón nắng trên sườn đón gió
    obj.location = (0.28, -0.28, 0.28)
    obj.rotation_euler = (math.radians(38), math.radians(16), math.radians(-28))
    obj.data.materials.append(materials["pottery"])

    vg = obj.vertex_groups.new(name="Bone_Amphora")
    vg.add([v.index for v in mesh.vertices], 1.0, 'REPLACE')

    arm_mod = obj.modifiers.new("Armature", 'ARMATURE')
    arm_mod.object = arm_obj

    return obj

amphora_obj = create_amphora(col_sandpile, mats, arm_obj)


def create_rocks(collection, materials, arm_obj):
    """3 viên đá sa thạch phong hóa góc cạnh nửa chìm nửa nổi tại chân cồn cát."""
    configs = [
        ((-0.72, -0.42, 0.08), (0.22, 0.16, 0.14), (0.2, 0.4, 0.6)),
        ((0.78, 0.15, 0.07),   (0.18, 0.14, 0.12), (0.4, -0.2, 1.2)),
        ((0.05, -0.92, 0.05),  (0.16, 0.12, 0.10), (-0.3, 0.5, 0.8)),
    ]
    rocks = []
    for i, (loc, sz, rot) in enumerate(configs):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co.x *= sz[0]
            v.co.y *= sz[1]
            v.co.z *= sz[2]
        bmesh.ops.bevel(bm, geom=bm.edges, offset=0.03, segments=1)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

        mesh = bpy.data.meshes.new(f"Mesh_Rock_{i}")
        bm.to_mesh(mesh)
        bm.free()

        obj = bpy.data.objects.new(f"Desert_Rock_{i}", mesh)
        collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = rot
        obj.data.materials.append(materials["rock"])

        vg = obj.vertex_groups.new(name="Bone_Rocks")
        vg.add([v.index for v in mesh.vertices], 1.0, 'REPLACE')

        arm_mod = obj.modifiers.new("Armature", 'ARMATURE')
        arm_mod.object = arm_obj
        rocks.append(obj)

    return rocks

rocks = create_rocks(col_sandpile, mats, arm_obj)


# ==========================================
# 7. ANIMATION 'blow_away' (36 FRAMES)
# ==========================================
bpy.context.view_layer.objects.active = arm_obj
bpy.ops.object.mode_set(mode='POSE')
pose_bones = arm_obj.pose.bones

action_blow = bpy.data.actions.new(name="blow_away")
arm_obj.animation_data_create()
arm_obj.animation_data.action = action_blow

def kf(pb, frame, loc=None, rot=None, scale=None):
    if loc is not None:
        pb.location = Vector(loc)
        pb.keyframe_insert(data_path="location", frame=frame)
    if rot is not None:
        pb.rotation_euler = Euler(rot, 'XYZ')
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)
    if scale is not None:
        pb.scale = Vector(scale)
        pb.keyframe_insert(data_path="scale", frame=frame)

puff_names = [name for name, _, _ in puff_configs]

# QUY TẮC CỐT LÕI:
# Bone 'Dune_Body' luôn giữ Location = (0, 0, 0) để đáy Z = 0 luôn gắn chặt vào mặt sàn!
# Scale Y cục bộ = Chiều cao Z thế giới.

# MỐC 1: Frame 1 (Trạng thái tĩnh ban đầu)
kf(pose_bones["Root"], 1, (0,0,0), (0,0,0), (1,1,1))
kf(pose_bones["Dune_Body"], 1, (0,0,0), (0,0,0), (1.0, 1.0, 1.0))
for p in puff_names:
    kf(pose_bones[p], 1, (0,0,0), (0,0,0), (0.001, 0.001, 0.001)) # Ẩn bên trong
kf(pose_bones["Bone_Amphora"], 1, (0,0,0), (0,0,0), (1,1,1))
kf(pose_bones["Bone_Rocks"], 1, (0,0,0), (0,0,0), (1,1,1))

# MỐC 2: Frame 6 (Gió táp tới - Anticipation & Uốn cong)
kf(pose_bones["Dune_Body"], 6, (0,0,0), (0.04, 0.0, 0.0), (1.05, 0.85, 1.05))
for p in puff_names:
    kf(pose_bones[p], 6, (0.0, 0.06, 0.04), (0.2, 0.2, 0.2), (0.45, 0.45, 0.45))
kf(pose_bones["Bone_Amphora"], 6, (0.02, 0.05, 0.03), (0.22, 0.10, 0.0), (1.0, 1.0, 1.0))
kf(pose_bones["Bone_Rocks"], 6, (-0.02, 0.02, 0.01), (0.05, 0.08, 0.0), (1.0, 1.0, 1.0))

# MỐC 3: Frame 14 (VỤ NỔ LỐC XOÁY CÁT - Sand Vortex Eruption)
# Cồn cát xẹp dẹp (Scale Y = 0.28), bè rộng (Scale X, Z = 1.25)
kf(pose_bones["Dune_Body"], 14, (0,0,0), (0.06, 0.0, 0.0), (1.25, 0.28, 1.25))

# 6 khối mây cát vươn cao cuộn trôn ốc
kf(pose_bones["Puff_North"], 14, (0.12, 0.60, 0.75), (1.2, 0.5, 2.2), (1.45, 1.45, 1.45))
kf(pose_bones["Puff_NE"],    14, (0.55, 0.40, 0.65), (0.8, 1.3, 1.8), (1.35, 1.35, 1.35))
kf(pose_bones["Puff_NW"],   14, (-0.50, 0.45, 0.60), (-0.8, 1.4, -1.6), (1.30, 1.30, 1.30))
kf(pose_bones["Puff_South"], 14, (0.05, -0.15, 0.55), (1.4, -0.7, 2.4), (1.40, 1.40, 1.40))
kf(pose_bones["Puff_SE"],    14, (0.50, -0.10, 0.50), (-1.0, -1.1, 1.6), (1.25, 1.25, 1.25))
kf(pose_bones["Puff_SW"],   14, (-0.45, -0.10, 0.50), (1.2, -1.0, -1.7), (1.25, 1.25, 1.25))

# Bình gốm bị lốc nhấc bổng lộn nhào
kf(pose_bones["Bone_Amphora"], 14, (0.15, 0.20, 0.35), (1.1, 0.7, 2.0), (1.0, 1.0, 1.0))
kf(pose_bones["Bone_Rocks"], 14, (-0.25, 0.15, 0.05), (0.6, 0.8, 0.4), (1.0, 1.0, 1.0))

# MỐC 4: Frame 22 (Cát tản rộng bay xa & Đụn cát phẳng lì sát sàn)
# Chiều cao ép sát sàn (Scale Y = 0.015 = 1.2cm), bè rộng (Scale X, Z = 1.45)
kf(pose_bones["Dune_Body"], 22, (0,0,0), (0,0,0), (1.45, 0.015, 1.45))

kf(pose_bones["Puff_North"], 22, (0.25, 1.10, 1.15), (2.4, 1.1, 4.2), (0.75, 0.75, 0.75))
kf(pose_bones["Puff_NE"],    22, (1.05, 0.85, 1.05), (1.6, 2.6, 3.6), (0.70, 0.70, 0.70))
kf(pose_bones["Puff_NW"],   22, (-0.95, 0.90, 1.00), (-1.7, 2.8, -3.2), (0.70, 0.70, 0.70))
kf(pose_bones["Puff_South"], 22, (0.08, -0.45, 0.90), (2.8, -1.5, 4.8), (0.75, 0.75, 0.75))
kf(pose_bones["Puff_SE"],    22, (0.95, -0.35, 0.85), (-2.1, -2.2, 3.2), (0.65, 0.65, 0.65))
kf(pose_bones["Puff_SW"],   22, (-0.90, -0.35, 0.85), (2.4, -2.0, -3.4), (0.65, 0.65, 0.65))

kf(pose_bones["Bone_Amphora"], 22, (0.45, 0.50, 0.08), (2.0, 1.4, 3.8), (0.65, 0.65, 0.65))
kf(pose_bones["Bone_Rocks"], 22, (-0.45, 0.35, 0.02), (1.2, 1.6, 0.8), (0.65, 0.65, 0.65))

# MỐC 5: Frame 32-36 (Biến mất hoàn toàn - Cleared)
for pb in pose_bones:
    kf(pb, 36, None, None, (0.0001, 0.0001, 0.0001))

bpy.ops.object.mode_set(mode='OBJECT')


# ==========================================
# 8. SÂN KHẤU, ĐÈN & CAMERA STUDIO CHUYÊN NGHIỆP
# ==========================================
col_stage = bpy.data.collections.new("StudioStage")
scene.collection.children.link(col_stage)

floor_mat = bpy.data.materials.new(name="Mat_Floor_Bedrock")
floor_mat.use_nodes = True
floor_bsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
floor_bsdf.inputs["Base Color"].default_value = (0.54, 0.42, 0.28, 1.0)
floor_bsdf.inputs["Roughness"].default_value = 0.95

bm_f = bmesh.new()
bmesh.ops.create_cube(bm_f, size=1.0)
for v in bm_f.verts:
    v.co.x *= 40.0
    v.co.y *= 40.0
    v.co.z *= 0.2
mesh_f = bpy.data.meshes.new("Floor_Mesh")
bm_f.to_mesh(mesh_f)
bm_f.free()
floor_obj = bpy.data.objects.new("Floor_Bedrock", mesh_f)
floor_obj.location = (0.0, 0.0, -0.1)
floor_obj.data.materials.append(floor_mat)
col_stage.objects.link(floor_obj)

# Đèn Mặt trời sa mạc góc xiên
sun_data = bpy.data.lights.new(name="Sun_Desert", type='SUN')
sun_data.energy = 5.2
sun_data.color = (1.0, 0.93, 0.82)
sun_obj = bpy.data.objects.new("Sun_Desert", sun_data)
col_stage.objects.link(sun_obj)
sun_obj.location = (8.0, -12.0, 16.0)
sun_obj.rotation_euler = Euler((math.radians(50), math.radians(14), math.radians(35)), 'XYZ')

fill_data = bpy.data.lights.new(name="Fill_Sky", type='AREA')
fill_data.energy = 180.0
fill_data.size = 14.0
fill_data.color = (0.75, 0.88, 1.0)
fill_obj = bpy.data.objects.new("Fill_Sky", fill_data)
col_stage.objects.link(fill_obj)
fill_obj.location = (-8.0, -10.0, 10.0)
fill_obj.rotation_euler = Euler((math.radians(48), 0, math.radians(-35)), 'XYZ')

rim_data = bpy.data.lights.new(name="Rim_Light", type='AREA')
rim_data.energy = 320.0
rim_data.size = 10.0
rim_data.color = (1.0, 0.86, 0.65)
rim_obj = bpy.data.objects.new("Rim_Light", rim_data)
col_stage.objects.link(rim_obj)
rim_obj.location = (0.0, 12.0, 8.0)
rim_obj.rotation_euler = Euler((math.radians(-40), 0, math.radians(180)), 'XYZ')

# Camera Studio (Góc phối cảnh 3/4 isometric chuẩn)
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
# 9. LƯU .BLEND VÀ RENDER CÁC GÓC DUYỆT
# ==========================================
output_blend = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_blowable_sand_pile.blend"
output_renders_dir = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\renders"
os.makedirs(output_renders_dir, exist_ok=True)

for mat_name, col in [
    ('Mat_Dune_Sand', (0.86, 0.58, 0.28, 1.0)),
    ('Mat_Sand_Puff', (0.95, 0.78, 0.52, 1.0)),
    ('Mat_Desert_Rock', (0.40, 0.28, 0.18, 1.0)),
    ('Mat_Ancient_Pottery', (0.76, 0.28, 0.12, 1.0)),
]:
    m = mats.get(mat_name.split('_')[1].lower())
    if m and m.node_tree:
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = col

bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print(f"[OK] Saved .blend to: {output_blend}")

# 1. Render Toàn cảnh Trạng thái Tĩnh (F1): Đụn cát uốn lượn sắc nét, gợn sóng, bình gốm và đá sa mạc
scene.frame_set(1)
setup_camera(cam_obj, (0.0, -3.4, 1.5), (0.0, 0.0, 0.38))
scene.render.filepath = os.path.join(output_renders_dir, "sand_render_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered overview to {scene.render.filepath}")

# 2. Render Cận cảnh Cổ vật & Gợn sóng (F1 Closeup)
setup_camera(cam_obj, (0.75, -0.85, 0.65), (0.28, -0.28, 0.28))
scene.render.filepath = os.path.join(output_renders_dir, "sand_render_closeup.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered closeup to {scene.render.filepath}")

# 3. Render Diễn biến Animation - Khung hình F6: Gió táp tới, đỉnh cát dạt về sau, mây cát trồi lên
scene.frame_set(6)
setup_camera(cam_obj, (0.0, -3.4, 1.5), (0.0, 0.0, 0.42))
scene.render.filepath = os.path.join(output_renders_dir, "sand_render_anim_f06.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered anim F6 to {scene.render.filepath}")

# 4. Render Diễn biến Animation - Khung hình F14: VỤ NỔ LỐC XOÁY CÁT CỰC ĐẠI
scene.frame_set(14)
setup_camera(cam_obj, (0.0, -3.4, 1.5), (0.0, 0.0, 0.55))
scene.render.filepath = os.path.join(output_renders_dir, "sand_render_anim_f14.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered anim F14 to {scene.render.filepath}")

# 5. Render Diễn biến Animation - Khung hình F22: Cát tản rộng bay xa, đụn cát xẹp sát đất sắp biến mất
scene.frame_set(22)
setup_camera(cam_obj, (0.0, -3.4, 1.5), (0.0, 0.0, 0.38))
scene.render.filepath = os.path.join(output_renders_dir, "sand_render_anim_f22.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered anim F22 to {scene.render.filepath}")

scene.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=output_blend)

print("[BLOWABLE SAND PILE BUILD & RENDER COMPLETE]")
