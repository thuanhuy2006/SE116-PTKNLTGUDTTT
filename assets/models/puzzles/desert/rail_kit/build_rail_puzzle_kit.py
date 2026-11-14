"""
Script xây dựng toàn bộ Bộ Asset 3D Rail Puzzle Kit bằng Blender 5.2:
- 3 Ray Cố định: Rail_Fixed_{Straight, Corner, Half}
- 3 Ray Chuyển mạch Ngày (Cam Hổ Phách): Rail_Switch_Day_{Straight, Corner, Half}
- 3 Ray Chuyển mạch Đêm (Tím Hồng): Rail_Switch_Night_{Straight, Corner, Half}
- 3 Bệ đỗ / Trạm: Pad_Start_Blue, Pad_Station_Grey, Pad_Goal_Red
- 1 Quả Cầu Đẩy: Puzzle_Ball_Orb (r = 0.55m, tâm (0,0,0))
- 1 Trụ Nhật Nguyệt: Rail_Day_Night_Totem (cao 2.35m, bệ 1.0x1.0m)

Hệ tọa độ & Khổ ray:
- CELL_SIZE = 2.0 m (Footprint nằm gọn trong [-1.0, +1.0])
- Chiều cao ray <= 0.12 m (mặt đáy Y=0 trong Godot)
- Khổ ray = 0.75 m (2 thanh ray cách tâm ±0.375 m)
- Quy ước hướng:
  + Straight: dọc -Z <-> +Z
  + Corner: góc cua 90° nối -Z <-> +X
  + Half: đoạn ray cụt từ tâm (0,0,0) tới mép -Z (0,0,-1.0)
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler, Matrix

# ==========================================
# 1. ĐƯỜNG DẪN & KHỞI TẠO SCENE
# ==========================================
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "textures"))
RENDERS_DIR = os.path.join(SCRIPT_DIR, "renders")
os.makedirs(RENDERS_DIR, exist_ok=True)
BLEND_FILE = os.path.join(SCRIPT_DIR, "desert_rail_kit.blend")

bpy.ops.wm.read_factory_settings(use_empty=True)

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 16
scene.cycles.use_denoising = True
scene.render.resolution_x = 1920
scene.render.resolution_y = 1080
scene.render.film_transparent = False

# Desert World Environment
world = bpy.data.worlds.new("DesertRailWorld")
scene.world = world
world.use_nodes = True
bg_node = world.node_tree.nodes.get("Background")
if bg_node:
    bg_node.inputs["Color"].default_value = (0.05, 0.04, 0.03, 1.0)
    bg_node.inputs["Strength"].default_value = 0.6


# ==========================================
# 2. VẬT LIỆU PBR CHUẨN SA MẠC CỔ ĐẠI
# ==========================================
def load_tex(filename):
    path = os.path.join(TEX_DIR, filename)
    if os.path.exists(path):
        return bpy.data.images.load(filepath=path)
    print(f"[WARN] Texture not found: {path}")
    return None

tex_sandstone_main = load_tex("tex_sandstone_main.png")
tex_sandstone_dark = load_tex("tex_sandstone_dark.png")
tex_ancient_bronze = load_tex("tex_ancient_bronze.png")
tex_amber_crystal = load_tex("tex_amber_crystal.png")
tex_cyan_crystal = load_tex("tex_cyan_crystal.png")
tex_cyan_rune = load_tex("tex_cyan_rune.png")
tex_dune_sand = load_tex("tex_dune_sand.png")

def make_material(name, base_col, roughness=0.5, metallic=0.0,
                  emission_col=None, emission_strength=0.0,
                  tex_img=None, tex_emission=False):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    
    bsdf.inputs["Base Color"].default_value = base_col
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    
    if emission_col and emission_strength > 0:
        bsdf.inputs["Emission Color"].default_value = emission_col
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    
    if tex_img:
        tex_node = nodes.new('ShaderNodeTexImage')
        tex_node.image = tex_img
        links.new(tex_node.outputs['Color'], bsdf.inputs['Base Color'])
        if tex_emission and emission_col and emission_strength > 0:
            links.new(tex_node.outputs['Color'], bsdf.inputs['Emission Color'])
            
    return mat

mats = {}

# 1. Sa thạch vàng ấm chính
mats["sandstone_main"] = make_material(
    "Mat_Sandstone_Main",
    base_col=(0.82, 0.64, 0.40, 1.0),
    roughness=0.88, metallic=0.0,
    tex_img=tex_sandstone_main
)

# 2. Sa thạch sẫm
mats["sandstone_dark"] = make_material(
    "Mat_Sandstone_Dark",
    base_col=(0.42, 0.28, 0.16, 1.0),
    roughness=0.92, metallic=0.0,
    tex_img=tex_sandstone_dark
)

# 3. Đồng cổ phong hóa
mats["ancient_bronze"] = make_material(
    "Mat_Ancient_Bronze",
    base_col=(0.70, 0.48, 0.24, 1.0),
    roughness=0.40, metallic=0.85,
    tex_img=tex_ancient_bronze
)

# 4. Công tắc Ngày: Hổ phách cam ấm áp
mats["switch_day"] = make_material(
    "Mat_Switch_Day",
    base_col=(1.0, 0.56, 0.14, 1.0),
    roughness=0.25, metallic=0.55,
    emission_col=(1.0, 0.56, 0.14, 1.0),
    emission_strength=1.6,
    tex_img=tex_amber_crystal,
    tex_emission=True
)

# 5. Công tắc Đêm: Tinh thể tím/hồng lạnh
mats["switch_night"] = make_material(
    "Mat_Switch_Night",
    base_col=(0.86, 0.30, 0.96, 1.0),
    roughness=0.25, metallic=0.35,
    emission_col=(0.86, 0.30, 0.96, 1.0),
    emission_strength=1.6,
    tex_img=None
)

# 6. Cổ tự ngọc lam (Start pad, Ball inlay)
mats["runic_turquoise"] = make_material(
    "Mat_Runic_Turquoise",
    base_col=(0.12, 0.75, 0.95, 1.0),
    roughness=0.20, metallic=0.10,
    emission_col=(0.15, 0.85, 1.0, 1.0),
    emission_strength=2.5,
    tex_img=tex_cyan_rune,
    tex_emission=True
)

# 7. Ấn đỏ Ruby chiến thắng (Goal pad)
mats["ruby_goal"] = make_material(
    "Mat_Ruby_Goal",
    base_col=(0.92, 0.10, 0.18, 1.0),
    roughness=0.18, metallic=0.20,
    emission_col=(1.0, 0.12, 0.22, 1.0),
    emission_strength=2.8,
    tex_img=None,
    tex_emission=False
)

# 8. Bệ đá Bazan xám đậm (Station pad)
mats["basalt_grey"] = make_material(
    "Mat_Basalt_Grey",
    base_col=(0.24, 0.24, 0.27, 1.0),
    roughness=0.85, metallic=0.10,
    tex_img=tex_sandstone_dark
)

# 9. Tinh thể Mặt Trời vàng rực (Totem Sun crest)
mats["amber_crystal"] = make_material(
    "Mat_Amber_Crystal",
    base_col=(1.0, 0.72, 0.15, 1.0),
    roughness=0.20, metallic=0.40,
    emission_col=(1.0, 0.72, 0.15, 1.0),
    emission_strength=3.0,
    tex_img=tex_amber_crystal,
    tex_emission=True
)

# 10. Cát sa mạc (Sàn studio render)
mats["dune_sand"] = make_material(
    "Mat_Dune_Sand",
    base_col=(0.82, 0.68, 0.44, 1.0),
    roughness=0.95, metallic=0.0,
    tex_img=tex_dune_sand
)


# ==========================================
# 3. HELPER FUNCTIONS TẠO MESH HÌNH HỌC & UV
# ==========================================
def apply_box_uvs(bm, uv_scale=1.0):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        norm = face.normal
        ax, ay, az = abs(norm.x), abs(norm.y), abs(norm.z)
        for loop in face.loops:
            co = loop.vert.co
            if ax >= ay and ax >= az:
                u, v = co.y * uv_scale, co.z * uv_scale
            elif ay >= ax and ay >= az:
                u, v = co.x * uv_scale, co.z * uv_scale
            else:
                u, v = co.x * uv_scale, co.y * uv_scale
            loop[uv_layer].uv = (u, v)

def apply_cyl_uvs(bm, uv_scale=1.0):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            u = math.atan2(co.y, co.x) / (2 * math.pi) + 0.5
            v = co.z * uv_scale
            loop[uv_layer].uv = (u, v)

def apply_sphere_uvs(bm):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            r = max(math.sqrt(co.x*co.x + co.y*co.y + co.z*co.z), 1e-6)
            u = math.atan2(co.y, co.x) / (2 * math.pi) + 0.5
            v = math.asin(max(min(co.z / r, 1.0), -1.0)) / math.pi + 0.5
            loop[uv_layer].uv = (u, v)

def add_box(bm, size, loc, bevel=0.0, segments=2):
    geom = bmesh.ops.create_cube(bm, size=1.0)
    verts = [v for v in geom['verts']]
    for v in verts:
        v.co.x = v.co.x * size[0] + loc[0]
        v.co.y = v.co.y * size[1] + loc[1]
        v.co.z = v.co.z * size[2] + loc[2]
    if bevel > 0.0:
        edges = [e for e in bm.edges if any(v in verts for v in e.verts)]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segments, profile=0.5, affect='EDGES')
    return verts

def add_cylinder(bm, radius, height, loc, segments=16, cap_ends=True):
    geom = bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=height
    )
    verts = [v for v in geom['verts']]
    for v in verts:
        v.co.x += loc[0]
        v.co.y += loc[1]
        v.co.z += loc[2]
    return verts

def add_sphere(bm, radius, loc, u_segs=24, v_segs=16):
    geom = bmesh.ops.create_uvsphere(
        bm,
        u_segments=u_segs,
        v_segments=v_segs,
        radius=radius
    )
    verts = [v for v in geom['verts']]
    for v in verts:
        v.co.x += loc[0]
        v.co.y += loc[1]
        v.co.z += loc[2]
    return verts

def add_torus(bm, r_major, r_minor, loc, seg_major=32, seg_minor=12, rot_euler=(0,0,0)):
    rot_mat = Euler(rot_euler, 'XYZ').to_matrix()
    verts = []
    faces = []
    for i in range(seg_major):
        theta = 2.0 * math.pi * i / seg_major
        c_th, s_th = math.cos(theta), math.sin(theta)
        ring_center = Vector((r_major * c_th, r_major * s_th, 0.0))
        rad_dir = Vector((c_th, s_th, 0.0))
        up_dir = Vector((0.0, 0.0, 1.0))
        
        for j in range(seg_minor):
            phi = 2.0 * math.pi * j / seg_minor
            p = ring_center + (rad_dir * math.cos(phi) + up_dir * math.sin(phi)) * r_minor
            p = (rot_mat @ p) + Vector(loc)
            verts.append(bm.verts.new(p))
            
    bm.verts.ensure_lookup_table()
    for i in range(seg_major):
        next_i = (i + 1) % seg_major
        for j in range(seg_minor):
            next_j = (j + 1) % seg_minor
            v0 = verts[i * seg_minor + j]
            v1 = verts[next_i * seg_minor + j]
            v2 = verts[next_i * seg_minor + next_j]
            v3 = verts[i * seg_minor + next_j]
            bm.faces.new((v0, v1, v2, v3))

def create_object_from_bm(name, bm, material, collection, uv_type='box'):
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if uv_type == 'box':
        apply_box_uvs(bm)
    elif uv_type == 'cyl':
        apply_cyl_uvs(bm)
    elif uv_type == 'sphere':
        apply_sphere_uvs(bm)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    
    obj = bpy.data.objects.new(name, mesh)
    if material:
        obj.data.materials.append(material)
    collection.objects.link(obj)
    return obj


# ==========================================
# 4. HÀM TẠO TỪNG ASSET TRONG COLLECTION
# ==========================================

# ------------------------------------------
# A. THIẾT KẾ CÁC MẪU RAY (STRAIGHT, CORNER, HALF)
# ------------------------------------------

def build_rail_straight(col, prefix, mat_slab, mat_rails, mat_groove, mat_crystal=None):
    # 1. Base Slab: 1.30 x 2.0 x 0.05 m, Y in [-1.0, +1.0], Z in [0.0, 0.05]
    bm = bmesh.new()
    add_box(bm, (1.30, 2.0, 0.05), (0.0, 0.0, 0.025), bevel=0.015)
    create_object_from_bm(f"{prefix}_BaseSlab", bm, mat_slab, col)
    
    # 2. Central Groove
    bm = bmesh.new()
    add_box(bm, (0.44, 2.0, 0.015), (0.0, 0.0, 0.045))
    create_object_from_bm(f"{prefix}_Groove", bm, mat_groove, col)
    
    # 3. Crystal Conduit (chỉ cho Switch Day/Night)
    if mat_crystal:
        bm = bmesh.new()
        add_box(bm, (0.12, 1.96, 0.015), (0.0, 0.0, 0.052))
        create_object_from_bm(f"{prefix}_CrystalConduit", bm, mat_crystal, col)
        
    # 4. Sleepers (Tà vẹt): 3 thanh tại Y = -0.65, 0.0, +0.65
    bm = bmesh.new()
    for y_s in [-0.65, 0.0, 0.65]:
        add_box(bm, (1.10, 0.16, 0.02), (0.0, y_s, 0.06), bevel=0.005)
    create_object_from_bm(f"{prefix}_Sleepers", bm, mat_groove, col)
    
    # 5. Rails (2 thanh đồng cổ tại X = ±0.375, Z in [0.065, 0.110])
    bm = bmesh.new()
    for x_r in [-0.375, 0.375]:
        add_box(bm, (0.06, 2.0, 0.045), (x_r, 0.0, 0.0875), bevel=0.008)
    create_object_from_bm(f"{prefix}_Rails", bm, mat_rails, col)
    
    # 6. Rail Top Crowns (cho Switch Day/Night)
    if mat_crystal:
        bm = bmesh.new()
        for x_r in [-0.375, 0.375]:
            add_box(bm, (0.034, 1.96, 0.012), (x_r, 0.0, 0.110), bevel=0.004)
        create_object_from_bm(f"{prefix}_RailCrowns", bm, mat_crystal, col)
        
    # 7. Clamps & Rivets
    bm = bmesh.new()
    for y_s in [-0.65, 0.0, 0.65]:
        for x_r in [-0.375, 0.375]:
            add_box(bm, (0.12, 0.18, 0.015), (x_r, y_s, 0.072), bevel=0.003)
            # 2 đinh tán nhỏ
            add_cylinder(bm, 0.012, 0.015, (x_r - 0.045, y_s, 0.080), segments=8)
            add_cylinder(bm, 0.012, 0.015, (x_r + 0.045, y_s, 0.080), segments=8)
    create_object_from_bm(f"{prefix}_Clamps", bm, mats["ancient_bronze"], col)


def build_rail_corner(col, prefix, mat_slab, mat_rails, mat_groove, mat_crystal=None):
    # Corner connects -Z edge (Blender: Y=1.0, X=0.0) to +X edge (Blender: X=1.0, Y=0.0)
    # Arc Center: C = (1.0, 1.0)
    # X(a) = 1.0 - R * cos(a), Y(a) = 1.0 - R * sin(a) for a in [0, pi/2]
    
    # 1. Base Slab: curved arc R_in = 0.35, R_out = 1.65 (width = 1.30 m)
    bm = bmesh.new()
    n_slices = 16
    r_in, r_out = 0.35, 1.65
    z_bot, z_top = 0.0, 0.05
    
    verts_strip = []
    for i in range(n_slices + 1):
        a = (math.pi * 0.5) * (i / n_slices)
        ca, sa = math.cos(a), math.sin(a)
        v0 = bm.verts.new(Vector((1.0 - r_in * ca, 1.0 - r_in * sa, z_bot)))
        v1 = bm.verts.new(Vector((1.0 - r_out * ca, 1.0 - r_out * sa, z_bot)))
        v2 = bm.verts.new(Vector((1.0 - r_out * ca, 1.0 - r_out * sa, z_top)))
        v3 = bm.verts.new(Vector((1.0 - r_in * ca, 1.0 - r_in * sa, z_top)))
        verts_strip.append((v0, v1, v2, v3))
        
    for i in range(n_slices):
        cur, nxt = verts_strip[i], verts_strip[i+1]
        bm.faces.new((cur[0], nxt[0], nxt[1], cur[1])) # bot
        bm.faces.new((cur[2], nxt[2], nxt[3], cur[3])) # top
        bm.faces.new((cur[1], nxt[1], nxt[2], cur[2])) # outer
        bm.faces.new((cur[3], nxt[3], nxt[0], cur[0])) # inner
    bm.faces.new((verts_strip[0][0], verts_strip[0][3], verts_strip[0][2], verts_strip[0][1])) # cap start
    bm.faces.new((verts_strip[-1][0], verts_strip[-1][1], verts_strip[-1][2], verts_strip[-1][3])) # cap end
    create_object_from_bm(f"{prefix}_BaseSlab", bm, mat_slab, col)
    
    # 2. Central Groove Arc: R in [0.78, 1.22], Z in [0.038, 0.051]
    bm = bmesh.new()
    rg_in, rg_out = 0.78, 1.22
    zg_bot, zg_top = 0.038, 0.051
    v_strip_g = []
    for i in range(n_slices + 1):
        a = (math.pi * 0.5) * (i / n_slices)
        ca, sa = math.cos(a), math.sin(a)
        v0 = bm.verts.new(Vector((1.0 - rg_in * ca, 1.0 - rg_in * sa, zg_bot)))
        v1 = bm.verts.new(Vector((1.0 - rg_out * ca, 1.0 - rg_out * sa, zg_bot)))
        v2 = bm.verts.new(Vector((1.0 - rg_out * ca, 1.0 - rg_out * sa, zg_top)))
        v3 = bm.verts.new(Vector((1.0 - rg_in * ca, 1.0 - rg_in * sa, zg_top)))
        v_strip_g.append((v0, v1, v2, v3))
    for i in range(n_slices):
        c, n = v_strip_g[i], v_strip_g[i+1]
        bm.faces.new((c[2], n[2], n[3], c[3]))
    create_object_from_bm(f"{prefix}_Groove", bm, mat_groove, col)
    
    # 3. Crystal Conduit Arc (chỉ Switch Day/Night)
    if mat_crystal:
        bm = bmesh.new()
        rc_in, rc_out = 0.94, 1.06
        zc_bot, zc_top = 0.045, 0.054
        v_strip_c = []
        for i in range(n_slices + 1):
            a = (math.pi * 0.5) * (i / n_slices)
            ca, sa = math.cos(a), math.sin(a)
            v0 = bm.verts.new(Vector((1.0 - rc_in * ca, 1.0 - rc_in * sa, zc_bot)))
            v1 = bm.verts.new(Vector((1.0 - rc_out * ca, 1.0 - rc_out * sa, zc_bot)))
            v2 = bm.verts.new(Vector((1.0 - rc_out * ca, 1.0 - rc_out * sa, zc_top)))
            v3 = bm.verts.new(Vector((1.0 - rc_in * ca, 1.0 - rc_in * sa, zc_top)))
            v_strip_c.append((v0, v1, v2, v3))
        for i in range(n_slices):
            c, n = v_strip_c[i], v_strip_c[i+1]
            bm.faces.new((c[2], n[2], n[3], c[3]))
            bm.faces.new((c[1], n[1], n[2], c[2]))
            bm.faces.new((c[3], n[3], n[0], c[0]))
        create_object_from_bm(f"{prefix}_CrystalConduit", bm, mat_crystal, col)
        
    # 4. Radial Sleepers: 3 tà vẹt tại a = 20°, 45°, 70°
    bm = bmesh.new()
    for deg in [20, 45, 70]:
        a = math.radians(deg)
        ca, sa = math.cos(a), math.sin(a)
        # Hướng pháp tuyến track: N = (-ca, -sa), Hướng tiếp tuyến: T = (sa, -ca)
        center_p = Vector((1.0 - 1.0 * ca, 1.0 - 1.0 * sa, 0.06))
        # Tà vẹt rộng 0.16 (theo T), dài 1.10 (theo N), cao 0.02
        half_len = 0.55
        half_w = 0.08
        rad_vec = Vector((-ca, -sa, 0.0))
        tan_vec = Vector((sa, -ca, 0.0))
        
        # 8 đỉnh của tà vẹt
        pts = []
        for sign_l in [-1, 1]:
            for sign_w in [-1, 1]:
                p_xy = center_p + rad_vec * (sign_l * half_len) + tan_vec * (sign_w * half_w)
                pts.append((p_xy.x, p_xy.y))
                
        v_b0 = bm.verts.new(Vector((pts[0][0], pts[0][1], 0.05)))
        v_b1 = bm.verts.new(Vector((pts[1][0], pts[1][1], 0.05)))
        v_b2 = bm.verts.new(Vector((pts[3][0], pts[3][1], 0.05)))
        v_b3 = bm.verts.new(Vector((pts[2][0], pts[2][1], 0.05)))
        v_t0 = bm.verts.new(Vector((pts[0][0], pts[0][1], 0.07)))
        v_t1 = bm.verts.new(Vector((pts[1][0], pts[1][1], 0.07)))
        v_t2 = bm.verts.new(Vector((pts[3][0], pts[3][1], 0.07)))
        v_t3 = bm.verts.new(Vector((pts[2][0], pts[2][1], 0.07)))
        
        bm.faces.new((v_b0, v_b1, v_b2, v_b3))
        bm.faces.new((v_t3, v_t2, v_t1, v_t0))
        bm.faces.new((v_b0, v_t0, v_t1, v_b1))
        bm.faces.new((v_b1, v_t1, v_t2, v_b2))
        bm.faces.new((v_b2, v_t2, v_t3, v_b3))
        bm.faces.new((v_b3, v_t3, v_t0, v_b0))
    create_object_from_bm(f"{prefix}_Sleepers", bm, mat_groove, col)
    
    # 5. Rails (2 thanh ray cong: R_inner = 0.625, R_outer = 1.375)
    def create_curved_rail_mesh(r_center, w_rail, z_b, z_t, n_s=18):
        bm_r = bmesh.new()
        r1, r2 = r_center - w_rail * 0.5, r_center + w_rail * 0.5
        v_s = []
        for i in range(n_s + 1):
            a = (math.pi * 0.5) * (i / n_s)
            ca, sa = math.cos(a), math.sin(a)
            v0 = bm_r.verts.new(Vector((1.0 - r1 * ca, 1.0 - r1 * sa, z_b)))
            v1 = bm_r.verts.new(Vector((1.0 - r2 * ca, 1.0 - r2 * sa, z_b)))
            v2 = bm_r.verts.new(Vector((1.0 - r2 * ca, 1.0 - r2 * sa, z_t)))
            v3 = bm_r.verts.new(Vector((1.0 - r1 * ca, 1.0 - r1 * sa, z_t)))
            v_s.append((v0, v1, v2, v3))
        for i in range(n_s):
            c, n = v_s[i], v_s[i+1]
            bm_r.faces.new((c[0], n[0], n[1], c[1]))
            bm_r.faces.new((c[2], n[2], n[3], c[3]))
            bm_r.faces.new((c[1], n[1], n[2], c[2]))
            bm_r.faces.new((c[3], n[3], n[0], c[0]))
        bm_r.faces.new((v_s[0][0], v_s[0][3], v_s[0][2], v_s[0][1]))
        bm_r.faces.new((v_s[-1][0], v_s[-1][1], v_s[-1][2], v_s[-1][3]))
        return bm_r
        
    bm_rails = bmesh.new()
    for r_c in [0.625, 1.375]:
        bm_sub = create_curved_rail_mesh(r_c, 0.06, 0.065, 0.110, 18)
        for face in bm_sub.faces:
            bm_rails.faces.new([bm_rails.verts.new(v.co) for v in face.verts])
        bm_sub.free()
    create_object_from_bm(f"{prefix}_Rails", bm_rails, mat_rails, col)
    
    # 6. Rail Crown Arc (chỉ Switch Day/Night)
    if mat_crystal:
        bm_crowns = bmesh.new()
        for r_c in [0.625, 1.375]:
            bm_sub = create_curved_rail_mesh(r_c, 0.034, 0.106, 0.114, 18)
            for face in bm_sub.faces:
                bm_crowns.faces.new([bm_crowns.verts.new(v.co) for v in face.verts])
            bm_sub.free()
        create_object_from_bm(f"{prefix}_RailCrowns", bm_crowns, mat_crystal, col)
        
    # 7. Clamps on Radial Sleepers
    bm_c = bmesh.new()
    for deg in [20, 45, 70]:
        a = math.radians(deg)
        ca, sa = math.cos(a), math.sin(a)
        for r_c in [0.625, 1.375]:
            pos = Vector((1.0 - r_c * ca, 1.0 - r_c * sa, 0.072))
            add_box(bm_c, (0.12, 0.12, 0.015), pos, bevel=0.003)
    create_object_from_bm(f"{prefix}_Clamps", bm_c, mats["ancient_bronze"], col)


def build_rail_half(col, prefix, mat_slab, mat_rails, mat_groove, mat_crystal=None):
    # Runs from center (0,0) to -Z edge (Blender: Y in [0.0, 1.0])
    
    # 1. Base Slab: 1.30 x 1.06 x 0.05 m, Y in [-0.06, 1.0]
    bm = bmesh.new()
    add_box(bm, (1.30, 1.06, 0.05), (0.0, 0.47, 0.025), bevel=0.015)
    create_object_from_bm(f"{prefix}_BaseSlab", bm, mat_slab, col)
    
    # 2. Central Groove
    bm = bmesh.new()
    add_box(bm, (0.44, 1.0, 0.015), (0.0, 0.50, 0.045))
    create_object_from_bm(f"{prefix}_Groove", bm, mat_groove, col)
    
    # 3. Crystal Conduit
    if mat_crystal:
        bm = bmesh.new()
        add_box(bm, (0.12, 0.96, 0.015), (0.0, 0.50, 0.052))
        create_object_from_bm(f"{prefix}_CrystalConduit", bm, mat_crystal, col)
        
    # 4. Sleepers (2 thanh tại Y = 0.35, 0.75)
    bm = bmesh.new()
    for y_s in [0.35, 0.75]:
        add_box(bm, (1.10, 0.16, 0.02), (0.0, y_s, 0.06), bevel=0.005)
    create_object_from_bm(f"{prefix}_Sleepers", bm, mat_groove, col)
    
    # 5. Terminal Stop Buffer at Y = 0.0
    bm = bmesh.new()
    add_box(bm, (0.96, 0.12, 0.05), (0.0, 0.0, 0.085), bevel=0.008)
    # 2 đệm chặn đầu ray
    add_cylinder(bm, 0.04, 0.06, (-0.375, 0.02, 0.09), segments=12)
    add_cylinder(bm, 0.04, 0.06, (0.375, 0.02, 0.09), segments=12)
    create_object_from_bm(f"{prefix}_TerminalBuffer", bm, mats["ancient_bronze"], col)
    
    # 6. Rails (Y in [0.04, 1.0])
    bm = bmesh.new()
    for x_r in [-0.375, 0.375]:
        add_box(bm, (0.06, 0.96, 0.045), (x_r, 0.52, 0.0875), bevel=0.008)
    create_object_from_bm(f"{prefix}_Rails", bm, mat_rails, col)
    
    # 7. Rail Crown
    if mat_crystal:
        bm = bmesh.new()
        for x_r in [-0.375, 0.375]:
            add_box(bm, (0.034, 0.94, 0.012), (x_r, 0.52, 0.110), bevel=0.004)
        create_object_from_bm(f"{prefix}_RailCrowns", bm, mat_crystal, col)
        
    # 8. Clamps
    bm = bmesh.new()
    for y_s in [0.35, 0.75]:
        for x_r in [-0.375, 0.375]:
            add_box(bm, (0.12, 0.18, 0.015), (x_r, y_s, 0.072), bevel=0.003)
            add_cylinder(bm, 0.012, 0.015, (x_r - 0.045, y_s, 0.080), segments=8)
            add_cylinder(bm, 0.012, 0.015, (x_r + 0.045, y_s, 0.080), segments=8)
    create_object_from_bm(f"{prefix}_Clamps", bm, mats["ancient_bronze"], col)


# ------------------------------------------
# B. THIẾT KẾ CÁC BỆ ĐỖ (START, STATION, GOAL)
# ------------------------------------------

def build_pad_start_blue(col):
    prefix = "Pad_Start_Blue"
    
    # 1. Octagonal Sandstone Base: radius 0.925 m, thickness 0.10 m (Z in [0.0, 0.10])
    bm = bmesh.new()
    add_cylinder(bm, radius=0.925, height=0.10, loc=(0.0, 0.0, 0.05), segments=8)
    create_object_from_bm(f"{prefix}_BasePlinth", bm, mats["sandstone_main"], col, uv_type='cyl')
    
    # 2. Outer Dark Octagonal Rim Ring: radius 0.78 -> 0.925, Z in [0.08, 0.102]
    bm = bmesh.new()
    add_cylinder(bm, radius=0.93, height=0.022, loc=(0.0, 0.0, 0.091), segments=8)
    create_object_from_bm(f"{prefix}_DarkRim", bm, mats["sandstone_dark"], col, uv_type='cyl')
    
    # 3. Glowing Cyan Runic Ring: radius 0.60 -> 0.70 m, Z in [0.100, 0.106]
    bm = bmesh.new()
    add_torus(bm, r_major=0.64, r_minor=0.025, loc=(0.0, 0.0, 0.102), seg_major=32, seg_minor=10)
    create_object_from_bm(f"{prefix}_RuneRing", bm, mats["runic_turquoise"], col)
    
    # 4. Central Saucer / Basin: shallow dish radius 0.44, depth 0.02 (Z in [0.08, 0.10])
    bm = bmesh.new()
    add_cylinder(bm, radius=0.45, height=0.016, loc=(0.0, 0.0, 0.092), segments=24)
    # 8-pointed star in the center
    for i in range(4):
        rot_a = i * (math.pi / 4.0)
        c, s = math.cos(rot_a), math.sin(rot_a)
        add_box(bm, (0.04, 0.60, 0.008), (0.0, 0.0, 0.101))
    create_object_from_bm(f"{prefix}_CenterStar", bm, mats["runic_turquoise"], col)
    
    # 5. Bronze Anchor Brackets at 4 corners
    bm = bmesh.new()
    for deg in [45, 135, 225, 315]:
        a = math.radians(deg)
        x = 0.82 * math.cos(a)
        y = 0.82 * math.sin(a)
        add_box(bm, (0.16, 0.12, 0.03), (x, y, 0.095), bevel=0.005)
        add_cylinder(bm, 0.015, 0.02, (x, y, 0.11), segments=8)
    create_object_from_bm(f"{prefix}_BronzeClamps", bm, mats["ancient_bronze"], col)


def build_pad_station_grey(col):
    prefix = "Pad_Station_Grey"
    
    # 1. Stepped Basalt Plinth: 1.80 x 1.80 m, Z in [0.0, 0.12]
    bm = bmesh.new()
    # Tier 1: 1.80 x 1.80 x 0.06 m, bevel=0.02
    add_box(bm, (1.80, 1.80, 0.06), (0.0, 0.0, 0.03), bevel=0.02)
    # Tier 2: 1.70 x 1.70 x 0.06 m, bevel=0.02
    add_box(bm, (1.70, 1.70, 0.06), (0.0, 0.0, 0.09), bevel=0.02)
    create_object_from_bm(f"{prefix}_Plinth", bm, mats["basalt_grey"], col)
    
    # 2. Central Ball Docking Dish: radius 0.55 m, depth 0.03 m (Z in [0.09, 0.12])
    bm = bmesh.new()
    add_cylinder(bm, radius=0.55, height=0.028, loc=(0.0, 0.0, 0.106), segments=32)
    create_object_from_bm(f"{prefix}_DockingDish", bm, mats["sandstone_dark"], col, uv_type='cyl')
    
    # 3. Bronze Outer Border Ring for the Dish
    bm = bmesh.new()
    add_torus(bm, r_major=0.56, r_minor=0.020, loc=(0.0, 0.0, 0.120), seg_major=32, seg_minor=10)
    # 4 Cross Rail Slots aligning with gauge 0.75m
    for rot in [0.0, math.pi * 0.5]:
        add_box(bm, (0.75, 1.80, 0.012), (0.0, 0.0, 0.116))
    create_object_from_bm(f"{prefix}_BronzeGuides", bm, mats["ancient_bronze"], col)
    
    # 4. Low Corner Stop Pegs (Chốt hãm 4 góc): Z in [0.12, 0.18]
    bm = bmesh.new()
    bm_caps = bmesh.new()
    for sx in [-0.64, 0.64]:
        for sy in [-0.64, 0.64]:
            add_box(bm, (0.16, 0.16, 0.06), (sx, sy, 0.15), bevel=0.01)
            # Bronze cap with rivet
            add_box(bm_caps, (0.18, 0.18, 0.018), (sx, sy, 0.18), bevel=0.005)
            add_cylinder(bm_caps, 0.015, 0.015, (sx, sy, 0.192), segments=8)
    create_object_from_bm(f"{prefix}_StopPegs", bm, mats["basalt_grey"], col)
    create_object_from_bm(f"{prefix}_StopCaps", bm_caps, mats["ancient_bronze"], col)


def build_pad_goal_red(col):
    prefix = "Pad_Goal_Red"
    
    # 1. Base Pedestal: 1.88 x 1.88 m, thickness 0.14 m (Z in [0.0, 0.14])
    bm = bmesh.new()
    # Bottom tier: dark stone 1.88 x 1.88 x 0.07 m
    add_box(bm, (1.88, 1.88, 0.07), (0.0, 0.0, 0.035), bevel=0.02)
    create_object_from_bm(f"{prefix}_BasePlinth", bm, mats["sandstone_dark"], col)
    
    # 2. Upper Platform: main sandstone 1.74 x 1.74 x 0.07 m (Z in [0.07, 0.14])
    # BỀ MẶT PHẲNG SẠCH HOÀN TOÀN Ở TÂM, KHÔNG CÓ TRỤ ĐỨNG
    bm = bmesh.new()
    add_box(bm, (1.74, 1.74, 0.07), (0.0, 0.0, 0.105), bevel=0.015)
    create_object_from_bm(f"{prefix}_Platform", bm, mats["sandstone_main"], col)
    
    # 3. Glowing Crimson Ruby Seal (Khảm phẳng trên mặt Z = 0.141)
    bm_ruby = bmesh.new()
    # Ruby Outer Ring: radius 0.58 -> 0.66
    add_cylinder(bm_ruby, radius=0.66, height=0.006, loc=(0.0, 0.0, 0.142), segments=32)
    # Central Ruby Sun Disk: radius 0.28
    add_cylinder(bm_ruby, radius=0.28, height=0.008, loc=(0.0, 0.0, 0.143), segments=24)
    # 8 Radial Ruby Rays
    for i in range(4):
        a = i * (math.pi / 4.0)
        c, s = math.cos(a), math.sin(a)
        add_box(bm_ruby, (0.06, 1.20, 0.006), (0.0, 0.0, 0.1425))
    create_object_from_bm(f"{prefix}_RubyGlyph", bm_ruby, mats["ruby_goal"], col, uv_type='cyl')
    
    # 4. Bronze Framing Ring & 4 Corner Guards
    bm_b = bmesh.new()
    add_torus(bm_b, r_major=0.69, r_minor=0.022, loc=(0.0, 0.0, 0.142), seg_major=32, seg_minor=10)
    add_torus(bm_b, r_major=0.38, r_minor=0.015, loc=(0.0, 0.0, 0.142), seg_major=24, seg_minor=8)
    for sx in [-0.75, 0.75]:
        for sy in [-0.75, 0.75]:
            add_box(bm_b, (0.22, 0.22, 0.025), (sx, sy, 0.140), bevel=0.008)
            add_cylinder(bm_b, 0.018, 0.02, (sx, sy, 0.155), segments=8)
    create_object_from_bm(f"{prefix}_BronzeTrim", bm_b, mats["ancient_bronze"], col)


# ------------------------------------------
# C. QUẢ CẦU ĐẨY (PUZZLE_BALL_ORB)
# ------------------------------------------

def build_puzzle_ball_orb(col):
    prefix = "Puzzle_Ball_Orb"
    r = 0.55 # Bán kính chuẩn 0.55m, tâm (0, 0, 0)
    
    # 1. Quả cầu chính bằng đồng cổ phong hóa
    bm = bmesh.new()
    add_sphere(bm, radius=r, loc=(0.0, 0.0, 0.0), u_segs=32, v_segs=24)
    create_object_from_bm(f"{prefix}_SphereBody", bm, mats["ancient_bronze"], col, uv_type='sphere')
    
    # 2. Dải ngọc lam xích đạo (Equatorial Rune Ring)
    bm_rune = bmesh.new()
    add_torus(bm_rune, r_major=r * 0.98, r_minor=0.035, loc=(0.0, 0.0, 0.0),
              seg_major=36, seg_minor=12, rot_euler=(0, 0, 0))
    # 3. Hai dải kinh tuyến (Meridian Rune Rings) giúp nhìn rõ chuyển động lăn mọi hướng
    add_torus(bm_rune, r_major=r * 0.98, r_minor=0.025, loc=(0.0, 0.0, 0.0),
              seg_major=36, seg_minor=10, rot_euler=(math.pi * 0.5, 0, 0))
    add_torus(bm_rune, r_major=r * 0.98, r_minor=0.025, loc=(0.0, 0.0, 0.0),
              seg_major=36, seg_minor=10, rot_euler=(0, math.pi * 0.5, 0))
    create_object_from_bm(f"{prefix}_RunicBands", bm_rune, mats["runic_turquoise"], col)
    
    # 4. Hoa thị đồng cổ tại 2 cực Bắc & Nam
    bm_caps = bmesh.new()
    for z_pole in [-r * 0.99, r * 0.99]:
        add_cylinder(bm_caps, radius=0.12, height=0.025, loc=(0.0, 0.0, z_pole), segments=16)
        for i in range(4):
            a = i * (math.pi / 4.0)
            add_box(bm_caps, (0.025, 0.20, 0.015), (0.0, 0.0, z_pole))
    create_object_from_bm(f"{prefix}_PolarCaps", bm_caps, mats["ancient_bronze"], col)


# ------------------------------------------
# D. TRỤ NHẬT NGUYỆT (RAIL_DAY_NIGHT_TOTEM)
# ------------------------------------------

def build_rail_totem(col):
    prefix = "Rail_Day_Night_Totem"
    # Cao tổng 2.35m, bệ 1.0 x 1.0m, trụ đôi Mặt Trời (-X) / Mặt Trăng (+X)
    
    # 1. Bệ đá sa thạch 2 tầng (Z in [0.0, 0.35])
    bm_base = bmesh.new()
    # Tier 1: 1.0 x 1.0 x 0.18 m
    add_box(bm_base, (1.0, 1.0, 0.18), (0.0, 0.0, 0.09), bevel=0.025)
    create_object_from_bm(f"{prefix}_BasePlinth", bm_base, mats["sandstone_main"], col)
    
    bm_tier2 = bmesh.new()
    # Tier 2: 0.84 x 0.84 x 0.17 m (Z in [0.18, 0.35])
    add_box(bm_tier2, (0.84, 0.84, 0.17), (0.0, 0.0, 0.265), bevel=0.02)
    # 4 Bronze Corner Brackets
    for sx in [-0.40, 0.40]:
        for sy in [-0.40, 0.40]:
            add_box(bm_tier2, (0.14, 0.14, 0.08), (sx, sy, 0.32), bevel=0.01)
    create_object_from_bm(f"{prefix}_BaseUpper", bm_tier2, mats["sandstone_dark"], col)
    
    # 2. Trụ Mặt Trời (Left / -X: X = -0.28, Z in [0.35, 1.95])
    bm_sun_col = bmesh.new()
    add_cylinder(bm_sun_col, radius=0.13, height=0.10, loc=(-0.28, 0.0, 0.40), segments=8)
    add_cylinder(bm_sun_col, radius=0.095, height=1.50, loc=(-0.28, 0.0, 1.20), segments=8)
    # Đỉnh trụ (capital)
    add_box(bm_sun_col, (0.24, 0.24, 0.10), (-0.28, 0.0, 2.00), bevel=0.02)
    create_object_from_bm(f"{prefix}_SunColumn", bm_sun_col, mats["sandstone_main"], col, uv_type='cyl')
    
    # Vòng chỉ đồng quấn quanh trụ Mặt Trời
    bm_sun_rings = bmesh.new()
    for z_r in [0.70, 1.05, 1.40, 1.75]:
        add_torus(bm_sun_rings, r_major=0.105, r_minor=0.016, loc=(-0.28, 0.0, z_r), seg_major=16, seg_minor=8)
    # 8 tia Mặt Trời đồng cổ
    for i in range(8):
        a = i * (math.pi / 4.0)
        rx = -0.28 + 0.18 * math.cos(a)
        rz = 2.18 + 0.18 * math.sin(a)
        add_box(bm_sun_rings, (0.025, 0.03, 0.10), (rx, 0.0, rz))
    create_object_from_bm(f"{prefix}_SunBronzeAccents", bm_sun_rings, mats["ancient_bronze"], col)
    
    # Viên ngọc Mặt Trời phát quang ấm áp (Z = 2.18)
    bm_sun_gem = bmesh.new()
    add_sphere(bm_sun_gem, radius=0.13, loc=(-0.28, 0.0, 2.18), u_segs=24, v_segs=16)
    create_object_from_bm(f"{prefix}_SunOrb", bm_sun_gem, mats["amber_crystal"], col, uv_type='sphere')
    
    # 3. Trụ Mặt Trăng (Right / +X: X = +0.28, Z in [0.35, 1.95])
    bm_moon_col = bmesh.new()
    add_cylinder(bm_moon_col, radius=0.13, height=0.10, loc=(0.28, 0.0, 0.40), segments=8)
    add_cylinder(bm_moon_col, radius=0.095, height=1.50, loc=(0.28, 0.0, 1.20), segments=8)
    add_box(bm_moon_col, (0.24, 0.24, 0.10), (0.28, 0.0, 2.00), bevel=0.02)
    create_object_from_bm(f"{prefix}_MoonColumn", bm_moon_col, mats["sandstone_dark"], col, uv_type='cyl')
    
    # Vòng chỉ đồng quấn quanh trụ Mặt Trăng
    bm_moon_rings = bmesh.new()
    for z_r in [0.70, 1.05, 1.40, 1.75]:
        add_torus(bm_moon_rings, r_major=0.105, r_minor=0.016, loc=(0.28, 0.0, z_r), seg_major=16, seg_minor=8)
    # Giá đỡ đồng trăng khuyết
    add_box(bm_moon_rings, (0.16, 0.12, 0.04), (0.28, 0.0, 2.06), bevel=0.01)
    create_object_from_bm(f"{prefix}_MoonBronzeAccents", bm_moon_rings, mats["ancient_bronze"], col)
    
    # Vầng Trăng Khuyết phát quang tím huyền bí (Z = 2.18)
    bm_crescent = bmesh.new()
    # Cấu tạo từ arc mặt cong
    r_moon_out, r_moon_in = 0.16, 0.10
    n_m = 16
    v_crescent = []
    for i in range(n_m + 1):
        a = -math.pi * 0.45 + (math.pi * 0.90) * (i / n_m)
        ca, sa = math.cos(a), math.sin(a)
        v0 = bm_crescent.verts.new(Vector((0.28 + r_moon_in * ca - 0.03, 0.025, 2.18 + r_moon_in * sa)))
        v1 = bm_crescent.verts.new(Vector((0.28 + r_moon_out * ca, 0.025, 2.18 + r_moon_out * sa)))
        v2 = bm_crescent.verts.new(Vector((0.28 + r_moon_out * ca, -0.025, 2.18 + r_moon_out * sa)))
        v3 = bm_crescent.verts.new(Vector((0.28 + r_moon_in * ca - 0.03, -0.025, 2.18 + r_moon_in * sa)))
        v_crescent.append((v0, v1, v2, v3))
    for i in range(n_m):
        c, n = v_crescent[i], v_crescent[i+1]
        bm_crescent.faces.new((c[0], n[0], n[1], c[1]))
        bm_crescent.faces.new((c[2], n[2], n[3], c[3]))
        bm_crescent.faces.new((c[1], n[1], n[2], c[2]))
        bm_crescent.faces.new((c[3], n[3], n[0], c[0]))
    create_object_from_bm(f"{prefix}_MoonCrescent", bm_crescent, mats["switch_night"], col)
    
    # 4. Vòng Hào Quang Trung Tâm (Central Halo Ring): Z = 1.65 m, nối đôi trụ
    bm_halo = bmesh.new()
    add_torus(bm_halo, r_major=0.42, r_minor=0.032, loc=(0.0, 0.0, 1.65),
              seg_major=32, seg_minor=10, rot_euler=(math.pi * 0.5, 0, 0))
    create_object_from_bm(f"{prefix}_HaloRingFrame", bm_halo, mats["ancient_bronze"], col)
    
    # Khảm phát quang nửa Trái (Cam) và nửa Phải (Tím) trên vòng Hào quang
    bm_halo_sun = bmesh.new()
    bm_halo_moon = bmesh.new()
    for i in range(16):
        a = (math.pi * 0.5) + (math.pi * i / 16)
        x = 0.42 * math.cos(a)
        z = 1.65 + 0.42 * math.sin(a)
        if x <= 0.0:
            add_cylinder(bm_halo_sun, radius=0.018, height=0.06, loc=(x, 0.0, z), segments=8)
        else:
            add_cylinder(bm_halo_moon, radius=0.018, height=0.06, loc=(x, 0.0, z), segments=8)
    create_object_from_bm(f"{prefix}_HaloSunRunes", bm_halo_sun, mats["amber_crystal"], col)
    create_object_from_bm(f"{prefix}_HaloMoonRunes", bm_halo_moon, mats["switch_night"], col)


# ==========================================
# 5. TẠO CÁC COLLECTION VÀ XÂY DỰNG 14 ASSETS
# ==========================================
def create_collection(name):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col

print("\n--- XÂY DỰNG 14 ASSETS RAIL PUZZLE KIT ---")

# 1-3. Fixed Rails
col_f_str = create_collection("Col_Rail_Fixed_Straight")
build_rail_straight(col_f_str, "Rail_Fixed_Straight", mats["sandstone_main"], mats["ancient_bronze"], mats["sandstone_dark"])

col_f_cor = create_collection("Col_Rail_Fixed_Corner")
build_rail_corner(col_f_cor, "Rail_Fixed_Corner", mats["sandstone_main"], mats["ancient_bronze"], mats["sandstone_dark"])

col_f_hlf = create_collection("Col_Rail_Fixed_Half")
build_rail_half(col_f_hlf, "Rail_Fixed_Half", mats["sandstone_main"], mats["ancient_bronze"], mats["sandstone_dark"])

# 4-6. Switch Day Rails
col_sd_str = create_collection("Col_Rail_Switch_Day_Straight")
build_rail_straight(col_sd_str, "Rail_Switch_Day_Straight", mats["sandstone_dark"], mats["ancient_bronze"], mats["sandstone_dark"], mats["switch_day"])

col_sd_cor = create_collection("Col_Rail_Switch_Day_Corner")
build_rail_corner(col_sd_cor, "Rail_Switch_Day_Corner", mats["sandstone_dark"], mats["ancient_bronze"], mats["sandstone_dark"], mats["switch_day"])

col_sd_hlf = create_collection("Col_Rail_Switch_Day_Half")
build_rail_half(col_sd_hlf, "Rail_Switch_Day_Half", mats["sandstone_dark"], mats["ancient_bronze"], mats["sandstone_dark"], mats["switch_day"])

# 7-9. Switch Night Rails
col_sn_str = create_collection("Col_Rail_Switch_Night_Straight")
build_rail_straight(col_sn_str, "Rail_Switch_Night_Straight", mats["sandstone_dark"], mats["ancient_bronze"], mats["sandstone_dark"], mats["switch_night"])

col_sn_cor = create_collection("Col_Rail_Switch_Night_Corner")
build_rail_corner(col_sn_cor, "Rail_Switch_Night_Corner", mats["sandstone_dark"], mats["ancient_bronze"], mats["sandstone_dark"], mats["switch_night"])

col_sn_hlf = create_collection("Col_Rail_Switch_Night_Half")
build_rail_half(col_sn_hlf, "Rail_Switch_Night_Half", mats["sandstone_dark"], mats["ancient_bronze"], mats["sandstone_dark"], mats["switch_night"])

# 10-12. Pads
col_p_start = create_collection("Col_Pad_Start_Blue")
build_pad_start_blue(col_p_start)

col_p_station = create_collection("Col_Pad_Station_Grey")
build_pad_station_grey(col_p_station)

col_p_goal = create_collection("Col_Pad_Goal_Red")
build_pad_goal_red(col_p_goal)

# 13. Ball Orb
col_orb = create_collection("Col_Puzzle_Ball_Orb")
build_puzzle_ball_orb(col_orb)

# 14. Day/Night Totem
col_totem = create_collection("Col_Rail_Day_Night_Totem")
build_rail_totem(col_totem)

print("[OK] Đã xây dựng hoàn tất toàn bộ 14 asset collections.")

# Ẩn 14 collection gốc khỏi ViewLayer để không chồng đè nhau tại gốc (0, 0, 0)
# Sa bàn StudioStage sẽ hiển thị qua các Collection Instance riêng biệt
source_collections = [
    col_f_str, col_f_cor, col_f_hlf,
    col_sd_str, col_sd_cor, col_sd_hlf,
    col_sn_str, col_sn_cor, col_sn_hlf,
    col_p_start, col_p_station, col_p_goal,
    col_orb, col_totem
]
for sc in source_collections:
    lc = bpy.context.view_layer.layer_collection.children.get(sc.name)
    if lc:
        lc.exclude = True


# ==========================================
# 6. STUDIO STAGE DÀNH RIÊNG CHO RENDER TỔNG QUAN
# ==========================================
print("\n--- THIẾT LẬP STUDIO SHOWCASE & CAMERA RENDER ---")

col_stage = create_collection("StudioStage")

# Sàn cát sa mạc
bm_floor = bmesh.new()
add_box(bm_floor, (26.0, 22.0, 0.4), (0.0, 0.0, -0.21))
create_object_from_bm("DesertStudioFloor", bm_floor, mats["dune_sand"], col_stage)

# Bố trí 14 Collection Instances thành sa bàn triển lãm:
# - Cột -2 (X = -4.8), Cột -1 (X = -2.4), Cột 0 (X = 0.0) -> Ray 3 loại
# - Cột +1 (X = +2.4), Cột +2 (X = +4.8) -> Totem & Pads & Ball
instances_map = [
    # Hàng 1 (Y = +3.2): Ray Cố Định
    (col_f_str,     (-4.8,  3.2, 0.0)),
    (col_f_cor,     (-2.4,  3.2, 0.0)),
    (col_f_hlf,     ( 0.0,  3.2, 0.0)),
    
    # Hàng 2 (Y = +0.8): Ray Công Tắc Ngày (Cam)
    (col_sd_str,    (-4.8,  0.8, 0.0)),
    (col_sd_cor,    (-2.4,  0.8, 0.0)),
    (col_sd_hlf,    ( 0.0,  0.8, 0.0)),
    
    # Hàng 3 (Y = -1.6): Ray Công Tắc Đêm (Tím)
    (col_sn_str,    (-4.8, -1.6, 0.0)),
    (col_sn_cor,    (-2.4, -1.6, 0.0)),
    (col_sn_hlf,    ( 0.0, -1.6, 0.0)),
    
    # Khu vực Bệ & Trụ & Cầu (X dương và hàng trước):
    # Trụ Nhật Nguyệt (cao 2.35m, bệ 1.0x1.0m) đặt nổi bật tại góc triển lãm
    (col_totem,     ( 3.6,  2.2, 0.0)),
    
    # Quả cầu đặt cao 0.55m trên bệ đỡ đồng nhỏ
    (col_orb,       ( 3.6, -1.0, 0.55)),
    
    # Hàng 4 (Y = -4.2): 3 Bệ đỗ
    (col_p_start,   (-3.6, -4.2, 0.0)),
    (col_p_station, ( 0.0, -4.2, 0.0)),
    (col_p_goal,    ( 3.6, -4.2, 0.0)),
]

for target_col, loc in instances_map:
    inst = bpy.data.objects.new(f"Inst_{target_col.name}", None)
    inst.instance_type = 'COLLECTION'
    inst.instance_collection = target_col
    inst.location = loc
    col_stage.objects.link(inst)

# Bệ đồng nhỏ đỡ quả bóng ở vị trí trưng bày
bm_orb_stand = bmesh.new()
add_cylinder(bm_orb_stand, radius=0.35, height=0.08, loc=(3.6, -1.0, 0.04), segments=24)
add_torus(bm_orb_stand, r_major=0.32, r_minor=0.03, loc=(3.6, -1.0, 0.08), seg_major=24, seg_minor=8)
create_object_from_bm("OrbDisplayStand", bm_orb_stand, mats["ancient_bronze"], col_stage)

# Ánh sáng Studio
# 1. Sun Key Light
sun_data = bpy.data.lights.new("SunKeyLight", type='SUN')
sun_data.energy = 4.0
sun_data.color = (1.0, 0.94, 0.85)
sun_obj = bpy.data.objects.new("SunKeyLight", sun_data)
sun_obj.location = (6.0, -8.0, 10.0)
sun_obj.rotation_euler = (math.radians(45.0), math.radians(15.0), math.radians(-30.0))
col_stage.objects.link(sun_obj)

# 2. Ambient Fill Light (Area Light)
area_data = bpy.data.lights.new("FillAreaLight", type='AREA')
area_data.energy = 180.0
area_data.size = 14.0
area_data.color = (0.75, 0.82, 0.95)
area_obj = bpy.data.objects.new("FillAreaLight", area_data)
area_obj.location = (-6.0, -6.0, 8.0)
area_obj.rotation_euler = (math.radians(40.0), math.radians(-20.0), math.radians(25.0))
col_stage.objects.link(area_obj)

# 3. Rim Accent Light
rim_data = bpy.data.lights.new("RimAccentLight", type='AREA')
rim_data.energy = 120.0
rim_data.size = 10.0
rim_data.color = (1.0, 0.85, 0.65)
rim_obj = bpy.data.objects.new("RimAccentLight", rim_data)
rim_obj.location = (2.0, 8.0, 7.0)
rim_obj.rotation_euler = (math.radians(-40.0), 0.0, math.radians(180.0))
col_stage.objects.link(rim_obj)

# Camera phối cảnh Studio
cam_data = bpy.data.cameras.new("OverviewCamera")
cam_data.lens = 42.0
cam_obj = bpy.data.objects.new("OverviewCamera", cam_data)
col_stage.objects.link(cam_obj)
scene.camera = cam_obj

cam_loc = Vector((0.0, -13.5, 9.8))
cam_target = Vector((0.0, -0.4, 0.3))
cam_obj.location = cam_loc
cam_dir = cam_target - cam_loc
cam_obj.rotation_euler = cam_dir.to_track_quat('-Z', 'Y').to_euler('XYZ')


# ==========================================
# 7. LƯU .BLEND VÀ RENDER ẢNH TỔNG QUAN
# ==========================================
bpy.ops.wm.save_as_mainfile(filepath=BLEND_FILE)
print(f"[OK] Đã lưu file .blend thành công: {BLEND_FILE}")

overview_render_path = os.path.join(RENDERS_DIR, "rail_kit_overview.png")
scene.render.filepath = overview_render_path
print(f"\n>>> ĐANG RENDER ẢNH TỔNG QUAN: {overview_render_path} ...")
bpy.ops.render.render(write_still=True)
print(f"[OK] Render hoàn tất: {overview_render_path}")
