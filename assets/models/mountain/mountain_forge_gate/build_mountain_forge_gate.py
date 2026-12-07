"""
Cổng Đại Lò Rèn (~9,4 x 6 x 10,3 m) – cổng vào màn boss, gắn vào ô cửa giữa mặt tiền Đại Lò Rèn (`caldera_forge_citadel`,
ô rộng 7,6 m, cao 8,2 m, sâu 5 m). Không còn tháp / tường cánh riêng: thân lò rèn là tường, cổng chỉ là khung cửa.
Quy ước kit: +Z lên, mặt trước +Y, đáy z = 0 = mặt chiếu nghỉ đầu bậc thềm, y = 0 = mặt tường lò rèn (tường ở y < 0).
Object con (Godot điều khiển riêng):
  - Frame            : má cổng bazan, vòm cuốn thấp, đố ngang, biển đồng (va chạm trong Godot tự dựng)
  - DoorLeft/DoorRight: cánh cửa – gốc object ở bản lề (mép ngoài), mở bằng xoay quanh trục Z vào trong (-Y)
  - GateSocket_1..3  : 3 hốc ấn trên biển đồng trên đỉnh vòm (material SealGlyph – sáng theo số ấn đã thắp)
  - LavaGlow         : cửa lò bán nguyệt trên hai cánh cửa, rãnh dung nham ở má cổng, khe lửa cuối lòng cổng
  - Recess           : lòng cổng tối phía sau cửa
"""
import math
import os
import sys

import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U

HALF = 3.5        # nửa bề rộng lòng cổng
DOOR_H = 5.8      # cao cánh cửa
SPRING = 6.2      # chân vòm (mặt trên đố ngang)
RISE = 1.75       # vòm nhô lên
JAMB_W = 1.2
PLATE_TOP = 9.3   # đỉnh tấm đá quanh vòm
BAY_HALF = 3.75   # nửa ô cửa của lò rèn
BAY_TOP = 8.15
BAY_DEPTH = 4.9

ARC_R = (HALF * HALF + RISE * RISE) / (2.0 * RISE)
ARC_CZ = SPRING + RISE - ARC_R
ARC_A = math.asin(HALF / ARC_R)     # nửa góc cung vòm


def arc_point(a: float, r: float = ARC_R) -> tuple:
    return math.sin(a) * r, ARC_CZ + math.cos(a) * r


def extrude_profile(bm, prof, y_front: float, depth: float, mat_idx: int = 0) -> None:
    """Đa giác (x, z) đùn theo -Y."""
    vs = [bm.verts.new((x, y_front, z)) for x, z in prof]
    face = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=(0.0, -depth, 0.0))
    faces = list({f for v in vs + moved for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def main():
    U.reset_scene()

    m_wall = U.make_textured_material("ForgeGateWall", "stone_wall_albedo.png", tint=(0.9, 0.88, 0.86, 1.0), roughness=0.86)
    m_basalt = U.make_textured_material("ForgeGateBasalt", "cooled_basalt_albedo.png", tint=(0.8, 0.82, 0.88, 1.0), roughness=0.9)
    m_iron = U.make_solid_material("ForgeGateIron", color=(0.2, 0.21, 0.25, 1.0), roughness=0.42, metallic=0.85)
    m_bronze = U.make_solid_material("ForgeGateBronze", color=(0.72, 0.5, 0.22, 1.0), roughness=0.36, metallic=0.85)
    m_lava = U.make_solid_material(
        "LavaGlow", color=(1.0, 0.45, 0.08, 1.0), roughness=0.4,
        emission_color=(1.0, 0.38, 0.05, 1.0), emission_strength=3.0,
    )
    m_glyph = U.make_solid_material(
        "SealGlyph", color=(0.45, 0.95, 1.0, 1.0), roughness=0.25,
        emission_color=(0.32, 0.9, 1.0, 1.0), emission_strength=2.6,
    )
    m_dark = U.make_solid_material("GateRecess", color=(0.02, 0.015, 0.02, 1.0), roughness=1.0)

    arc_n = 14
    arc = [arc_point(-ARC_A + 2.0 * ARC_A * i / arc_n) for i in range(arc_n + 1)]

    bm = bmesh.new()
    jx = HALF + JAMB_W * 0.5
    for sx in (-1.0, 1.0):
        # Má cổng: trụ bazan trên đế, đai sắt + gờ đồng, mũ trụ đỡ chân vòm
        U.add_box(bm, (JAMB_W, 1.8, SPRING), (sx * jx, 0.2, SPRING * 0.5), bevel=0.06, mat_idx=1)
        U.add_box(bm, (JAMB_W + 0.16, 2.1, 0.7), (sx * jx, 0.2, 0.35), bevel=0.05, mat_idx=1)
        for z in (1.5, 4.9):
            U.add_box(bm, (JAMB_W + 0.1, 1.95, 0.36), (sx * jx, 0.2, z), bevel=0.03, mat_idx=2)
            U.add_box(bm, (JAMB_W + 0.16, 2.02, 0.1), (sx * jx, 0.2, z + 0.22), bevel=0.02, mat_idx=3)
        U.add_box(bm, (JAMB_W + 0.18, 2.15, 0.5), (sx * jx, 0.2, SPRING), bevel=0.04, mat_idx=2)
        U.add_box(bm, (JAMB_W + 0.22, 2.22, 0.12), (sx * jx, 0.2, SPRING + 0.3), bevel=0.02, mat_idx=3)
    # Tấm đá quanh vòm (khoét cung) áp vào mặt tường lò rèn
    prof = [(x, z) for x, z in arc] + [(HALF + JAMB_W, SPRING), (HALF + JAMB_W, PLATE_TOP), (-HALF - JAMB_W, PLATE_TOP), (-HALF - JAMB_W, SPRING)]
    extrude_profile(bm, prof, 0.55, 1.2, 0)
    U.add_box(bm, (2.0 * (HALF + JAMB_W) + 0.3, 1.3, 0.4), (0.0, 0.1, PLATE_TOP + 0.1), bevel=0.05, mat_idx=2)
    # Đá nêm vòm + đá khóa đồng
    n = 11
    for i in range(n):
        am = -ARC_A + 2.0 * ARC_A * (i + 0.5) / n
        r_mid = ARC_R + 0.48
        x, z = arc_point(am, r_mid)
        chord = 2.0 * r_mid * math.sin(ARC_A / n) + 0.05
        U.add_box(bm, (chord, 1.5, 0.96), (x, 0.15, z), (0.0, math.degrees(am), 0.0), bevel=0.05, mat_idx=1 if i % 2 else 0)
    crown = SPRING + RISE
    U.add_box(bm, (1.0, 1.75, 1.2), (0.0, 0.2, crown + 0.42), bevel=0.06, mat_idx=3)
    # Đố ngang trên cánh cửa + song sắt trước cửa lò bán nguyệt
    U.add_box(bm, (2.0 * HALF, 0.7, 0.42), (0.0, -0.75, SPRING - 0.2), bevel=0.03, mat_idx=2)
    for k in range(-3, 4):
        x = k * 0.95
        top = ARC_CZ + math.sqrt(ARC_R * ARC_R - x * x)
        U.add_box(bm, (0.2, 0.26, top - SPRING + 0.2), (x, -0.55, (top + SPRING) * 0.5), bevel=0.02, mat_idx=2)
    # Biển đồng 3 hốc ấn trên đỉnh vòm
    front = 0.85
    shield_z = PLATE_TOP + 0.35
    U.add_box(bm, (4.6, 0.5, 1.3), (0.0, front - 0.1, shield_z), bevel=0.06, mat_idx=3)
    for sz in (-0.7, 0.7):
        U.add_box(bm, (4.9, 0.6, 0.16), (0.0, front - 0.1, shield_z + sz), bevel=0.02, mat_idx=2)
    for i in range(3):
        U.add_prism(bm, 6, 0.5, 0.5, 0.16, ((i - 1) * 1.35, front + 0.1, shield_z), (-90.0, 0, 0), bevel=0.02, mat_idx=2)
    U.new_mesh_object("Frame", bm, [m_wall, m_basalt, m_iron, m_bronze], uv_scale=0.25)

    # --- Hốc ấn (sáng theo số ấn đã thắp) ---
    for i in range(3):
        bg = bmesh.new()
        U.add_prism(bg, 6, 0.38, 0.38, 0.1, ((i - 1) * 1.35, front + 0.22, shield_z), (-90.0, 0, 0), bevel=0.01)
        U.new_mesh_object(f"GateSocket_{i + 1}", bg, [m_glyph], uv_scale=0.5)

    # --- Dung nham: cửa lò bán nguyệt, rãnh má cổng, khe lửa cuối lòng cổng ---
    bl = bmesh.new()
    extrude_profile(bl, arc, -0.72, 0.2)
    for sx in (-1.0, 1.0):
        U.add_box(bl, (0.26, 0.12, 2.7), (sx * jx, 1.08, 3.2), bevel=0.02)
        U.add_box(bl, (0.3, 0.12, 6.0), (sx * 2.2, -BAY_DEPTH + 0.35, 3.4))
    U.add_box(bl, (4.7, 0.12, 0.3), (0.0, -BAY_DEPTH + 0.35, 6.3))
    U.new_mesh_object("LavaGlow", bl, [m_lava], uv_scale=0.5)

    # --- Lòng cổng tối phía sau cửa: vách cuối, hai bên, trần ---
    br = bmesh.new()
    U.add_box(br, (BAY_HALF * 2.0, 0.2, BAY_TOP), (0.0, -BAY_DEPTH + 0.1, BAY_TOP * 0.5))
    for sx in (-1.0, 1.0):
        U.add_box(br, (0.1, BAY_DEPTH - 0.75, BAY_TOP), (sx * BAY_HALF, -(BAY_DEPTH + 0.75) * 0.5, BAY_TOP * 0.5))
    U.add_box(br, (BAY_HALF * 2.0, BAY_DEPTH - 0.95, 0.1), (0.0, -(BAY_DEPTH + 0.95) * 0.5, BAY_TOP))
    U.new_mesh_object("Recess", br, [m_dark], uv_scale=0.5)

    # --- 2 cánh cửa: gốc ở bản lề, khép sau vách phong ấn ---
    door_w = HALF - 0.05
    for sx, name in ((-1.0, "DoorLeft"), (1.0, "DoorRight")):
        bd = bmesh.new()
        # tọa độ cục bộ: bản lề ở x = 0, cánh trải về phía tâm cổng (-sx)
        cxl = -sx * door_w * 0.5
        U.add_box(bd, (door_w, 0.35, DOOR_H - 0.05), (cxl, 0, DOOR_H * 0.5 + 0.025), bevel=0.03, mat_idx=0)
        for z in (0.8, 2.9, 5.0):
            U.add_box(bd, (door_w + 0.02, 0.48, 0.32), (cxl, 0, z), bevel=0.02, mat_idx=1)
            for k in range(4):
                U.add_prism(bd, 6, 0.1, 0.07, 0.12, (cxl - sx * (k - 1.5) * door_w * 0.24, 0.24, z), (-90.0, 0, 0), mat_idx=1)
        U.add_box(bd, (0.28, 0.46, DOOR_H - 0.1), (-sx * (door_w - 0.2), 0, DOOR_H * 0.5), bevel=0.02, mat_idx=1)
        U.add_prism(bd, 10, 0.42, 0.42, 0.1, (-sx * (door_w - 0.75), 0.24, 2.9), (-90.0, 0, 0), mat_idx=1)
        ob = U.new_mesh_object(name, bd, [m_iron, m_bronze], uv_scale=0.4)
        ob.location = Vector((sx * HALF, -0.75, 0.0))

    U.finalize_and_export(HERE, "mountain_forge_gate")


if __name__ == "__main__":
    main()
