"""
Build script for: desert_quarry_crane
Tháp Trục Cẩu Đá & Giàn Giáo Gỗ Khổng Lồ (Ancient Wooden Crane & Quarry Scaffolding)
cho Quần Thể Khai Quật & Mỏ Cổ Đại ở Vùng Trũng Tây Bắc (Desert Region V3).

Kích thước mục tiêu:
  - Rộng (X): ~7.2 m
  - Sâu  (Y trong Blender / Z trong Godot): ~6.8 m
  - Cao  (Z trong Blender / Y trong Godot): ~9.6 m
Cấu trúc:
  1. Đế Đá Sa Thạch Đối Trọng (Sandstone Ballast Plinths & Anchors) ở 4 góc + 2 khối đá khai quật dưới đất
  2. Khung Giàn Giáo Gỗ 2 Tầng (2-Tier Heavy Timber Scaffolding):
     - 6 cột trụ gỗ chính + hệ giằng chéo chữ X (cross-bracing) + 2 sàn ván gỗ (ở z=3.0m và z=5.8m)
     - Thang gỗ leo lên tầng 1 và tầng 2 + lan can gỗ & đai sắt/đồng ở các khớp nối
  3. Hệ Trục Tời & Bánh Đà Gỗ (Windlass Drum, Spokes & Ratchet Gear) ở tầng 1
  4. Cần Trục Đôi Vươn Cao (Twin A-Frame Jib Boom) nghiêng từ tầng 2 vươn ra phía trước (-Y) tới độ cao z=9.5m
  5. Ròng Rọc Đỉnh, Dây Cáp Thừng Chằng & Khối Đá Phù Văn Cổ Đại Treo Lơ Lửng (Suspended Hieroglyphic Monolith Block)
"""

import os
import sys
import math
import random

try:
    import bpy
    import bmesh
    from mathutils import Vector, Matrix, Euler
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
BLEND_PATH = os.path.join(SCRIPT_DIR, "desert_quarry_crane.blend")
GLB_PATH = os.path.join(SCRIPT_DIR, "desert_quarry_crane.glb")


# ==============================================================================
# 1. PROCEDURAL TEXTURES (PIL)
# ==============================================================================
def generate_textures():
    from PIL import Image, ImageDraw, ImageFilter

    # 1a. Weathered Desert Timber (tex_crane_wood.png)
    w_path = os.path.join(SCRIPT_DIR, "tex_crane_wood.png")
    S = 512
    rng = random.Random(20261122)
    img = Image.new("RGB", (S, S), (118, 82, 48))
    draw = ImageDraw.Draw(img)
    for y in range(S):
        grain = int(12 * math.sin(y * 0.19) + 7 * math.sin(y * 0.53) + rng.randint(-6, 6))
        r = max(55, min(168, 118 + grain))
        g = max(38, min(122, 82 + int(grain * 0.72)))
        b = max(22, min(78, 48 + int(grain * 0.45)))
        draw.line([(0, y), (S, y)], fill=(r, g, b))
    # Plank seams & sun-bleached dust streaks
    for px in range(64, S, 64):
        draw.line([(px, 0), (px, S)], fill=(54, 35, 18), width=3)
        draw.line([(px + 2, 0), (px + 2, S)], fill=(148, 108, 68), width=1)
    for _ in range(180):
        x0 = rng.randint(0, S - 1)
        y0 = rng.randint(0, S - 40)
        ln = rng.randint(18, 65)
        col = (90, 60, 34) if rng.random() < 0.6 else (146, 110, 72)
        draw.line([(x0, y0), (x0, min(S - 1, y0 + ln))], fill=col, width=1)
    img = img.filter(ImageFilter.SMOOTH)
    img.save(w_path)

    # 1b. Braided Hemp Rope & Lashing (tex_crane_rope.png)
    r_path = os.path.join(SCRIPT_DIR, "tex_crane_rope.png")
    img_r = Image.new("RGB", (S, S), (186, 152, 98))
    draw_r = ImageDraw.Draw(img_r)
    for y in range(0, S, 16):
        draw_r.rectangle([0, y, S, y + 7], fill=(198, 164, 106))
        draw_r.rectangle([0, y + 8, S, y + 15], fill=(154, 122, 74))
        for x in range(-S, S, 20):
            draw_r.line([(x, y), (x + 16, y + 16)], fill=(116, 88, 48), width=2)
    img_r = img_r.filter(ImageFilter.SMOOTH)
    img_r.save(r_path)

    # 1c. Quarried Sandstone & Golden Hieroglyphic Relief (tex_crane_sandstone.png)
    s_path = os.path.join(SCRIPT_DIR, "tex_crane_sandstone.png")
    img_s = Image.new("RGB", (S, S), (212, 174, 118))
    draw_s = ImageDraw.Draw(img_s)
    for y in range(S):
        strata = int(10 * math.sin(y * 0.08) + 6 * math.cos(y * 0.23) + rng.randint(-5, 5))
        c = (
            max(140, min(242, 212 + strata)),
            max(110, min(204, 174 + int(strata * 0.85))),
            max(70, min(150, 118 + int(strata * 0.65))),
        )
        draw_s.line([(0, y), (S, y)], fill=c)
    # Chisel marks & block joints
    for by in range(0, S, 85):
        draw_s.line([(0, by), (S, by)], fill=(138, 106, 66), width=3)
    for _ in range(140):
        cx = rng.randint(10, S - 30)
        cy = rng.randint(10, S - 10)
        draw_s.line([(cx, cy), (cx + rng.randint(8, 22), cy + rng.randint(-3, 3))], fill=(156, 122, 78), width=2)
    # Carved golden sun-disc & glyph border band in the middle
    draw_s.rectangle([24, 190, S - 24, 322], outline=(128, 94, 54), width=4)
    draw_s.rectangle([34, 200, S - 34, 312], fill=(178, 140, 88))
    draw_s.ellipse([212, 212, 300, 300], fill=(235, 188, 72), outline=(120, 82, 32), width=4)
    for gx in [70, 125, 355, 415]:
        draw_s.rectangle([gx, 222, gx + 28, 290], fill=(224, 178, 68), outline=(120, 82, 32), width=2)
    img_s = img_s.filter(ImageFilter.SMOOTH)
    img_s.save(s_path)

    # 1d. Aged Bronze / Forged Iron Fittings (tex_crane_metal.png)
    m_path = os.path.join(SCRIPT_DIR, "tex_crane_metal.png")
    img_m = Image.new("RGB", (S, S), (96, 76, 52))
    draw_m = ImageDraw.Draw(img_m)
    for _ in range(350):
        x0 = rng.randint(0, S - 1)
        y0 = rng.randint(0, S - 1)
        r0 = rng.randint(4, 18)
        col = (118, 94, 62) if rng.random() < 0.5 else (72, 56, 38)
        draw_m.ellipse([x0 - r0, y0 - r0, x0 + r0, y0 + r0], fill=col)
    img_m = img_m.filter(ImageFilter.GaussianBlur(1.5))
    img_m.save(m_path)

    return w_path, r_path, s_path, m_path


# ==============================================================================
# 2. MATERIALS & GEOMETRY HELPERS
# ==============================================================================
def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in bpy.data.meshes:
        bpy.data.meshes.remove(block)
    for block in bpy.data.materials:
        bpy.data.materials.remove(block)
    for block in bpy.data.images:
        bpy.data.images.remove(block)


def make_mat(name, tex_path, roughness=0.82, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex = nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(tex_path)
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def unwrap_box_uv(bm, uv_layer, scale=0.35):
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def add_beam(bm, p0, p1, width, thick, mat_idx=0):
    """Tạo dầm gỗ hoặc thanh giằng đi từ p0 đến p1 với tiết diện chữ nhật width x thick."""
    v0 = Vector(p0)
    v1 = Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-4:
        return
    z_axis = diff.normalized()
    up_ref = Vector((0, 0, 1)) if abs(z_axis.z) < 0.95 else Vector((0, 1, 0))
    x_axis = up_ref.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()

    rot = Matrix((x_axis, y_axis, z_axis)).transposed().to_4x4()
    mid = (v0 + v1) * 0.5
    xf = Matrix.Translation(mid) @ rot @ Matrix.Diagonal((width, thick, length, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=xf)
    for v in res["verts"]:
        for f in v.link_faces:
            f.material_index = mat_idx


def add_box(bm, center, size, rot_euler=(0.0, 0.0, 0.0), mat_idx=0, taper_top=1.0):
    rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    xf = Matrix.Translation(center) @ rot
    res = bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    for v in res["verts"]:
        local = v.co.copy()
        tf = taper_top if local.z > 0 else 1.0
        local.x *= sx * tf
        local.y *= sy * tf
        local.z *= sz
        v.co = xf @ local
    for v in res["verts"]:
        for f in v.link_faces:
            f.material_index = mat_idx


def add_cylinder(bm, center, radius, length, axis="Z", segments=12, mat_idx=0):
    if axis == "X":
        rot = Euler((0.0, math.pi * 0.5, 0.0), "XYZ").to_matrix().to_4x4()
    elif axis == "Y":
        rot = Euler((math.pi * 0.5, 0.0, 0.0), "XYZ").to_matrix().to_4x4()
    else:
        rot = Matrix.Identity(4)
    xf = Matrix.Translation(center) @ rot
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=True,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=length,
        matrix=xf,
    )
    for v in res["verts"]:
        for f in v.link_faces:
            f.material_index = mat_idx


def add_rope_segment(bm, p0, p1, radius=0.055, segments=8, mat_idx=1):
    v0 = Vector(p0)
    v1 = Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-4:
        return
    z_axis = diff.normalized()
    up_ref = Vector((0, 0, 1)) if abs(z_axis.z) < 0.95 else Vector((0, 1, 0))
    x_axis = up_ref.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    rot = Matrix((x_axis, y_axis, z_axis)).transposed().to_4x4()
    mid = (v0 + v1) * 0.5
    xf = Matrix.Translation(mid) @ rot
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=True,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=length,
        matrix=xf,
    )
    for v in res["verts"]:
        for f in v.link_faces:
            f.material_index = mat_idx


def add_lashing_ring(bm, center, rx, ry, height=0.22, mat_idx=1):
    add_box(bm, center, (rx, ry, height), mat_idx=mat_idx)


# ==============================================================================
# 3. BUILD CRANE & SCAFFOLDING GEOMETRY
# ==============================================================================
def build_crane_model():
    clear_scene()
    w_path = os.path.join(SCRIPT_DIR, "tex_crane_wood.png")
    r_path = os.path.join(SCRIPT_DIR, "tex_crane_rope.png")
    s_path = os.path.join(SCRIPT_DIR, "tex_crane_sandstone.png")
    m_path = os.path.join(SCRIPT_DIR, "tex_crane_metal.png")
    if not all(os.path.exists(p) for p in [w_path, r_path, s_path, m_path]):
        w_path, r_path, s_path, m_path = generate_textures()

    mat_wood = make_mat("MatCraneWood", w_path, roughness=0.86, metallic=0.0)
    mat_rope = make_mat("MatCraneRope", r_path, roughness=0.90, metallic=0.0)
    mat_stone = make_mat("MatCraneSandstone", s_path, roughness=0.84, metallic=0.0)
    mat_metal = make_mat("MatCraneMetal", m_path, roughness=0.45, metallic=0.65)

    # Material indices:
    # 0 = Wood, 1 = Rope, 2 = Sandstone, 3 = Metal
    bm = bmesh.new()

    # ------------------------------------------------------------------
    # A. 6 ĐẾ ĐÁ ĐỐI TRỌNG (Sandstone Ballast Plinths)
    # Khung tháp: X in [-2.4, 2.4], Y in [-1.2, 2.6] (mặt trước là -Y)
    # ------------------------------------------------------------------
    post_xy = [
        (-2.35, -1.15),
        (0.00, -1.15),
        (2.35, -1.15),
        (-2.35, 2.15),
        (0.00, 2.15),
        (2.35, 2.15),
    ]
    for px, py in post_xy:
        # Đế đá sa thạch vát nhẹ + vòng đai đồng giữ chân cột
        add_box(bm, (px, py, 0.24), (0.86, 0.86, 0.48), mat_idx=2, taper_top=0.88)
        add_box(bm, (px, py, 0.52), (0.54, 0.54, 0.14), mat_idx=3)

    # Đối trọng đá lớn ở đuôi giàn giáo (Y = +2.15) để cân bằng cần cẩu
    add_box(bm, (-1.18, 2.15, 0.44), (1.35, 1.05, 0.88), mat_idx=2, taper_top=0.92)
    add_box(bm, (1.18, 2.15, 0.44), (1.35, 1.05, 0.88), mat_idx=2, taper_top=0.92)
    # Dây thừng chằng khối đối trọng vào dầm đuôi
    for rx in [-1.45, -0.90, 0.90, 1.45]:
        add_box(bm, (rx, 2.15, 0.46), (0.14, 1.12, 0.92), mat_idx=1)

    # ------------------------------------------------------------------
    # B. CỘT TRỤ GỖ CHÍNH & DẦM NGANG 2 TẦNG (Z1 = 3.0m, Z2 = 5.8m)
    # ------------------------------------------------------------------
    Z1 = 3.05
    Z2 = 5.85
    for px, py in post_xy:
        top_z = Z2 + 0.45
        add_beam(bm, (px, py, 0.48), (px, py, top_z), 0.34, 0.34, mat_idx=0)
        # Vòng dây thừng buộc khớp ở tầng 1 và tầng 2
        add_lashing_ring(bm, (px, py, Z1), 0.44, 0.44, 0.24, mat_idx=1)
        add_lashing_ring(bm, (px, py, Z2), 0.44, 0.44, 0.24, mat_idx=1)

    # Dầm ngang dọc X và Y ở chân (z=0.65), tầng 1 (Z1) và tầng 2 (Z2)
    for hz in [0.65, Z1, Z2]:
        # Dầm X mặt trước (-1.15) và mặt sau (2.15)
        add_beam(bm, (-2.65, -1.15, hz), (2.65, -1.15, hz), 0.28, 0.28, mat_idx=0)
        add_beam(bm, (-2.65, 2.15, hz), (2.65, 2.15, hz), 0.28, 0.28, mat_idx=0)
        # Dầm Y nối trước-sau ở 3 hàng cột
        for px in [-2.35, 0.00, 2.35]:
            add_beam(bm, (px, -1.55, hz), (px, 2.55, hz), 0.28, 0.28, mat_idx=0)

    # ------------------------------------------------------------------
    # C. HỆ GIẰNG CHÉO CHỮ X (Cross-Bracing)
    # ------------------------------------------------------------------
    # Mặt bên trái (-2.35) và phải (+2.35)
    for px in [-2.35, 2.35]:
        # Tầng dưới (0.65 -> Z1)
        add_beam(bm, (px, -1.15, 0.70), (px, 2.15, Z1 - 0.10), 0.18, 0.18, mat_idx=0)
        add_beam(bm, (px, 2.15, 0.70), (px, -1.15, Z1 - 0.10), 0.18, 0.18, mat_idx=0)
        add_lashing_ring(bm, (px, 0.50, (0.70 + Z1 - 0.10) * 0.5), 0.28, 0.28, 0.22, mat_idx=1)
        # Tầng trên (Z1 -> Z2)
        add_beam(bm, (px, -1.15, Z1 + 0.10), (px, 2.15, Z2 - 0.10), 0.18, 0.18, mat_idx=0)
        add_beam(bm, (px, 2.15, Z1 + 0.10), (px, -1.15, Z2 - 0.10), 0.18, 0.18, mat_idx=0)
        add_lashing_ring(bm, (px, 0.50, (Z1 + Z2) * 0.5), 0.28, 0.28, 0.22, mat_idx=1)

    # Mặt lưng (+2.15) và mặt trước (-1.15, ở 2 khoang trái/phải)
    for x_a, x_b in [(-2.35, 0.0), (0.0, 2.35)]:
        xm = (x_a + x_b) * 0.5
        # Lưng dưới
        add_beam(bm, (x_a, 2.15, 0.70), (x_b, 2.15, Z1 - 0.10), 0.17, 0.17, mat_idx=0)
        add_beam(bm, (x_b, 2.15, 0.70), (x_a, 2.15, Z1 - 0.10), 0.17, 0.17, mat_idx=0)
        add_lashing_ring(bm, (xm, 2.15, (0.70 + Z1 - 0.10) * 0.5), 0.26, 0.26, 0.22, mat_idx=1)
        # Lưng trên
        add_beam(bm, (x_a, 2.15, Z1 + 0.10), (x_b, 2.15, Z2 - 0.10), 0.17, 0.17, mat_idx=0)
        add_beam(bm, (x_b, 2.15, Z1 + 0.10), (x_a, 2.15, Z2 - 0.10), 0.17, 0.17, mat_idx=0)
        add_lashing_ring(bm, (xm, 2.15, (Z1 + Z2) * 0.5), 0.26, 0.26, 0.22, mat_idx=1)
        # Mặt trước tầng trên
        add_beam(bm, (x_a, -1.15, Z1 + 0.10), (x_b, -1.15, Z2 - 0.10), 0.16, 0.16, mat_idx=0)
        add_beam(bm, (x_b, -1.15, Z1 + 0.10), (x_a, -1.15, Z2 - 0.10), 0.16, 0.16, mat_idx=0)

    # ------------------------------------------------------------------
    # D. SÀN VÁN GỖ 2 TẦNG, LAN CAN & THANG LEO (Plank Decks, Guardrails & Ladders)
    # ------------------------------------------------------------------
    for hz in [Z1, Z2]:
        num_planks = 9
        y_start = -1.42
        y_step = 3.85 / num_planks
        for i in range(num_planks):
            py = y_start + (i + 0.5) * y_step
            add_box(bm, (0.0, py, hz + 0.17), (5.25, y_step * 0.88, 0.09), mat_idx=0)

        # Lan can bảo vệ ở tầng 1 và tầng 2
        rail_z = hz + 1.05
        for px in [-2.35, 0.0, 2.35]:
            add_beam(bm, (px, 2.15, hz + 0.2), (px, 2.15, rail_z + 0.1), 0.16, 0.16, mat_idx=0)
        add_beam(bm, (-2.45, 2.15, rail_z), (2.45, 2.15, rail_z), 0.14, 0.14, mat_idx=0)
        for px in [-2.35, 2.35]:
            add_beam(bm, (px, -1.15, rail_z), (px, 2.15, rail_z), 0.14, 0.14, mat_idx=0)

    # Thang gỗ nghiêng bên sườn trái (X = -2.85) leo từ đất lên tầng 1
    lad_x0, lad_x1 = -2.95, -2.55
    for ly in [0.15, 0.85]:
        add_beam(bm, (lad_x0, ly, 0.0), (lad_x1, ly, Z1 + 0.35), 0.12, 0.14, mat_idx=0)
    for step_i in range(9):
        t = (step_i + 1) / 10.0
        sx = lad_x0 + (lad_x1 - lad_x0) * t
        sz = (Z1 + 0.2) * t
        add_beam(bm, (sx, 0.12, sz), (sx, 0.88, sz), 0.09, 0.09, mat_idx=0)

    # Thang gỗ tầng 1 lên tầng 2 bên sườn phải (X = 2.65)
    for ly in [0.15, 0.85]:
        add_beam(bm, (2.75, ly, Z1 + 0.18), (2.48, ly, Z2 + 0.35), 0.12, 0.14, mat_idx=0)
    for step_i in range(8):
        t = (step_i + 1) / 9.0
        sx = 2.75 + (2.48 - 2.75) * t
        sz = (Z1 + 0.18) + (Z2 - Z1) * t
        add_beam(bm, (sx, 0.12, sz), (sx, 0.88, sz), 0.09, 0.09, mat_idx=0)

    # ------------------------------------------------------------------
    # E. TRỤC TỜI CUỐN DÂY & BÁNH ĐÀ GỖ (Windlass Drum & Spoke Wheel ở Tầng 1)
    # ------------------------------------------------------------------
    winch_y = 0.75
    winch_z = Z1 + 0.95
    # 2 trụ đỡ trục tời
    for wx in [-1.15, 1.15]:
        add_beam(bm, (wx, winch_y - 0.45, Z1 + 0.18), (wx, winch_y, winch_z + 0.25), 0.24, 0.24, mat_idx=0)
        add_beam(bm, (wx, winch_y + 0.45, Z1 + 0.18), (wx, winch_y, winch_z + 0.25), 0.24, 0.24, mat_idx=0)
        add_box(bm, (wx, winch_y, winch_z), (0.32, 0.38, 0.38), mat_idx=3)
    # Trục gỗ chính & cuộn dây thừng lớn ở giữa
    add_cylinder(bm, (0.0, winch_y, winch_z), 0.28, 2.65, axis="X", segments=12, mat_idx=0)
    add_cylinder(bm, (0.0, winch_y, winch_z), 0.42, 1.55, axis="X", segments=14, mat_idx=1)
    # Bánh đà 6 tay quay ở đầu trục phải (X = 1.45)
    wheel_x = 1.42
    for ang_i in range(3):
        ang = ang_i * math.pi / 3.0
        dy = math.cos(ang) * 1.05
        dz = math.sin(ang) * 1.05
        add_beam(bm, (wheel_x, winch_y - dy, winch_z - dz), (wheel_x, winch_y + dy, winch_z + dz), 0.11, 0.11, mat_idx=0)
    # Vành bánh đà bát giác
    for seg_i in range(8):
        a0 = seg_i * math.tau / 8.0
        a1 = (seg_i + 1) * math.tau / 8.0
        r_w = 0.85
        p0 = (wheel_x, winch_y + math.cos(a0) * r_w, winch_z + math.sin(a0) * r_w)
        p1 = (wheel_x, winch_y + math.cos(a1) * r_w, winch_z + math.sin(a1) * r_w)
        add_beam(bm, p0, p1, 0.12, 0.12, mat_idx=0)

    # ------------------------------------------------------------------
    # F. CẦN TRỤC ĐÔI CHỮ A VƯƠN CAO (Twin A-Frame Jib Boom)
    # Gốc ở tầng 2 (Y = -0.85, Z = Z2 + 0.25), đỉnh vươn ra trước (Y = -3.35, Z = 9.35)
    # ------------------------------------------------------------------
    jib_tip_y = -3.35
    jib_tip_z = 9.35
    # 2 dầm cần cẩu chính chụm nhẹ về phía đỉnh
    add_beam(bm, (-1.35, -0.85, Z2 + 0.22), (-0.42, jib_tip_y, jib_tip_z), 0.30, 0.30, mat_idx=0)
    add_beam(bm, (1.35, -0.85, Z2 + 0.22), (0.42, jib_tip_y, jib_tip_z), 0.30, 0.30, mat_idx=0)
    # Các thanh ngang bậc thang trên cần trục & vòng dây buộc
    for t_jib in [0.25, 0.50, 0.75, 0.96]:
        jx = 1.35 + (0.42 - 1.35) * t_jib
        jy = -0.85 + (jib_tip_y - (-0.85)) * t_jib
        jz = (Z2 + 0.22) + (jib_tip_z - (Z2 + 0.22)) * t_jib
        add_beam(bm, (-jx - 0.18, jy, jz), (jx + 0.18, jy, jz), 0.20, 0.20, mat_idx=0)
        add_lashing_ring(bm, (-jx, jy, jz), 0.38, 0.38, 0.22, mat_idx=1)
        add_lashing_ring(bm, (jx, jy, jz), 0.38, 0.38, 0.22, mat_idx=1)

    # Cột chống phụ phía lưng (Kingpost / Rear Mast) ở Y = 1.15, vươn tới Z = 8.40
    mast_y = 1.15
    mast_z = 8.40
    add_beam(bm, (-0.85, mast_y, Z2 + 0.20), (-0.35, mast_y, mast_z), 0.24, 0.24, mat_idx=0)
    add_beam(bm, (0.85, mast_y, Z2 + 0.20), (0.35, mast_y, mast_z), 0.24, 0.24, mat_idx=0)
    add_beam(bm, (-0.55, mast_y, mast_z - 0.1), (0.55, mast_y, mast_z - 0.1), 0.22, 0.22, mat_idx=0)

    # Trục và Bánh Ròng Rọc Đỉnh Cần Cẩu (Top Sheave Pulley)
    add_beam(bm, (-0.65, jib_tip_y, jib_tip_z), (0.65, jib_tip_y, jib_tip_z), 0.18, 0.18, mat_idx=3)
    add_cylinder(bm, (0.0, jib_tip_y, jib_tip_z), 0.44, 0.26, axis="X", segments=14, mat_idx=0)
    add_cylinder(bm, (0.0, jib_tip_y, jib_tip_z), 0.48, 0.08, axis="X", segments=14, mat_idx=3)

    # Dây cáp thừng giằng từ đỉnh Cần Cẩu -> Đỉnh Cột Phụ -> Neo Đối Trọng Đuôi
    for side_s in [-1.0, 1.0]:
        add_rope_segment(
            bm,
            (side_s * 0.42, jib_tip_y, jib_tip_z),
            (side_s * 0.35, mast_y, mast_z - 0.1),
            radius=0.06,
            mat_idx=1,
        )
        add_rope_segment(
            bm,
            (side_s * 0.35, mast_y, mast_z - 0.1),
            (side_s * 1.45, 2.15, Z2 + 0.25),
            radius=0.06,
            mat_idx=1,
        )
        add_rope_segment(
            bm,
            (side_s * 1.45, 2.15, Z2 + 0.25),
            (side_s * 1.45, 2.15, 0.85),
            radius=0.06,
            mat_idx=1,
        )

    # Dây cáp chính từ Trục Tời tầng 1 -> Ròng rọc đỉnh cần cẩu -> Ròng rọc móc treo dưới
    hook_z = 5.15
    add_rope_segment(bm, (0.0, winch_y, winch_z + 0.35), (0.0, jib_tip_y, jib_tip_z + 0.32), radius=0.065, mat_idx=1)
    add_rope_segment(bm, (-0.12, jib_tip_y, jib_tip_z - 0.2), (-0.12, jib_tip_y, hook_z), radius=0.06, mat_idx=1)
    add_rope_segment(bm, (0.12, jib_tip_y, jib_tip_z - 0.2), (0.12, jib_tip_y, hook_z), radius=0.06, mat_idx=1)

    # Cụm ròng rọc dưới & dầm gỗ gánh đá (Spreader Beam)
    add_box(bm, (0.0, jib_tip_y, hook_z), (0.46, 0.36, 0.44), mat_idx=3)
    add_beam(bm, (-1.05, jib_tip_y, hook_z - 0.32), (1.05, jib_tip_y, hook_z - 0.32), 0.24, 0.24, mat_idx=0)

    # ------------------------------------------------------------------
    # G. KHỐI ĐÁ ĐIÊU KHẮC PHÙ VĂN CỔ ĐẠI TREO LƠ LỬNG (Suspended Carved Monolith)
    # Treo ở độ cao Z in [2.15 .. 4.15] phía trước tháp (Y = -3.35)
    # ------------------------------------------------------------------
    block_cz = 3.15
    # Thân khối đá sa thạch chạm khắc cổ ngữ vàng
    add_box(bm, (0.0, jib_tip_y, block_cz), (1.75, 1.35, 1.90), mat_idx=2, taper_top=0.92)
    # Mũ chóp đá bậc thang phía trên khối đá
    add_box(bm, (0.0, jib_tip_y, block_cz + 1.05), (1.42, 1.10, 0.24), mat_idx=2, taper_top=0.85)
    # Đai dây thừng quấn chữ thập quanh khối đá & 4 dây cáp treo lên dầm gánh
    for rx in [-0.58, 0.58]:
        add_box(bm, (rx, jib_tip_y, block_cz), (0.16, 1.44, 1.98), mat_idx=1)
        for ry_off in [-0.55, 0.55]:
            add_rope_segment(
                bm,
                (rx * 1.35, jib_tip_y, hook_z - 0.32),
                (rx, jib_tip_y + ry_off, block_cz + 0.92),
                radius=0.05,
                mat_idx=1,
            )
    for bz_off in [-0.48, 0.48]:
        add_box(bm, (0.0, jib_tip_y, block_cz + bz_off), (1.84, 1.44, 0.16), mat_idx=1)

    # ------------------------------------------------------------------
    # H. BỆ ĐÁ KHAI QUẬT DƯỚI ĐẤT (Quarried Stone Blocks on Ground below Jib)
    # Đặt ngay bên dưới khối đá treo (Y = -3.35, Z = 0..0.85) để tạo bố cục chân thực
    # & đồng thời làm collider dưới đất cho vùng chân cần cẩu
    # ------------------------------------------------------------------
    add_box(bm, (-0.85, -2.85, 0.42), (1.45, 1.25, 0.84), rot_euler=(0.0, 0.0, 0.08), mat_idx=2, taper_top=0.94)
    add_box(bm, (0.92, -3.05, 0.34), (1.30, 1.15, 0.68), rot_euler=(0.0, 0.0, -0.12), mat_idx=2, taper_top=0.94)
    # Hai thanh tà-vẹt gỗ kê đá dưới đất
    add_beam(bm, (-1.65, -2.45, 0.08), (1.65, -2.45, 0.08), 0.18, 0.16, mat_idx=0)
    add_beam(bm, (-1.65, -3.45, 0.08), (1.65, -3.45, 0.08), 0.18, 0.16, mat_idx=0)

    # Finalize mesh
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv_layer = bm.loops.layers.uv.verify()
    unwrap_box_uv(bm, uv_layer, scale=0.32)

    mesh = bpy.data.meshes.new("QuarryCraneMesh")
    bm.to_mesh(mesh)
    bm.free()

    for m in [mat_wood, mat_rope, mat_stone, mat_metal]:
        mesh.materials.append(m)

    obj = bpy.data.objects.new("QuarryCrane", mesh)
    bpy.context.collection.objects.link(obj)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print(f"Saved: {BLEND_PATH} and {GLB_PATH}")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
        print("Generated textures for desert_quarry_crane.")
    else:
        build_crane_model()
