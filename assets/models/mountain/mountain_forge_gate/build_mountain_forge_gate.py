"""
Cổng Đại Lò Rèn (~25 x 7.5 x 16 m) – cổng vào màn boss ở Nền Đại Lò Rèn (thay cổng dịch chuyển nhỏ cũ).
Vòm đá cuốn giữa 2 tháp bazan + tường cánh hai bên (đặt chạm vách để không đi vòng được),
2 cánh cửa sắt lớn, lòng cổng sâu tối (Godot đặt hiệu ứng dịch chuyển trong `PortalAnchor`).
Quy ước kit: +Z lên, mặt trước +Y (Godot quay theo hướng người chơi tới), đáy z = 0.
Object con (Godot điều khiển riêng):
  - Frame            : tháp, vòm, tường cánh, mái sừng đe, lò than trên tháp (va chạm trong Godot tự dựng)
  - DoorLeft/DoorRight: cánh cửa – gốc object ở bản lề (mép ngoài), mở bằng xoay quanh trục Z vào trong (-Y)
  - GateSocket_1..3  : 3 hốc ấn trên lá chắn đỉnh vòm (material SealGlyph – sáng theo số ấn đã thắp)
  - LavaGlow         : rãnh dung nham + than trong lò (material LavaGlow)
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

OPEN_W = 7.0      # bề rộng lòng cổng
JAMB_H = 6.6      # cao tới chân vòm
ARCH_R = OPEN_W * 0.5
TOWER_W = 4.6
TOWER_H = 13.5
DEPTH = 4.0       # dày khối cổng (theo Y)
WING_LEN = 5.0    # tường cánh mỗi bên
WING_H = 9.0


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

    half = OPEN_W * 0.5
    tx = half + TOWER_W * 0.5  # tâm tháp theo X

    bm = bmesh.new()
    # --- Bệ móng bazan chạy suốt chiều ngang ---
    total_w = OPEN_W + TOWER_W * 2 + WING_LEN * 2
    U.add_box(bm, (total_w, DEPTH + 1.2, 0.8), (0, 0, 0.4), bevel=0.06, mat_idx=1)
    # --- 2 tháp ---
    for sx in (-1.0, 1.0):
        cx = sx * tx
        U.add_box(bm, (TOWER_W, DEPTH, TOWER_H), (cx, 0, TOWER_H * 0.5), bevel=0.08, mat_idx=0)
        # Trụ ốp góc bazan
        for ox in (-1.0, 1.0):
            U.add_box(bm, (0.8, DEPTH + 0.5, TOWER_H - 0.6), (cx + ox * (TOWER_W * 0.5 - 0.2), 0, (TOWER_H - 0.6) * 0.5), bevel=0.06, mat_idx=1)
        # Đai sắt + gờ đồng
        for z in (3.2, 8.4):
            U.add_box(bm, (TOWER_W + 0.3, DEPTH + 0.3, 0.5), (cx, 0, z), bevel=0.04, mat_idx=2)
            U.add_box(bm, (TOWER_W + 0.42, DEPTH + 0.42, 0.14), (cx, 0, z + 0.3), bevel=0.02, mat_idx=3)
        # Mái sừng đe vểnh lên ở đỉnh tháp
        U.add_box(bm, (TOWER_W + 1.4, DEPTH + 1.4, 0.6), (cx, 0, TOWER_H + 0.3), bevel=0.08, mat_idx=2)
        for hx in (-1.0, 1.0):
            U.add_box(bm, (1.8, DEPTH + 1.2, 0.5), (cx + hx * (TOWER_W * 0.5 + 0.9), 0, TOWER_H + 0.55), (0, -hx * 20.0, 0), bevel=0.06, mat_idx=2)
            U.add_box(bm, (0.6, DEPTH + 0.9, 0.42), (cx + hx * (TOWER_W * 0.5 + 1.7), 0, TOWER_H + 0.9), (0, -hx * 26.0, 0), bevel=0.04, mat_idx=3)
        # Bồn than trên đỉnh tháp
        U.add_prism(bm, 8, 1.1, 1.45, 0.9, (cx, 0, TOWER_H + 0.6), (0, 0, 22.5), bevel=0.04, mat_idx=2)
        # Ô lò (lò rèn) ở chân tháp mặt trước
        U.add_box(bm, (2.0, 0.5, 2.0), (cx, DEPTH * 0.5 + 0.05, 1.9), bevel=0.05, mat_idx=2)
        # Tường cánh + răng cưa
        wx = sx * (half + TOWER_W + WING_LEN * 0.5)
        U.add_box(bm, (WING_LEN + 0.4, DEPTH * 0.7, WING_H), (wx, 0, WING_H * 0.5), bevel=0.06, mat_idx=0)
        for k in range(3):
            mx = sx * (half + TOWER_W + 0.9 + k * 1.75)
            U.add_box(bm, (1.0, DEPTH * 0.7 + 0.2, 0.9), (mx, 0, WING_H + 0.45), bevel=0.05, mat_idx=1)
        U.add_box(bm, (WING_LEN + 0.6, DEPTH * 0.7 + 0.3, 0.4), (wx, 0, 2.4), bevel=0.03, mat_idx=2)

    # --- Vòm cuốn: đá nêm theo nửa vòng tròn + đá khóa đỉnh ---
    n = 11
    for i in range(n):
        a0 = math.pi * i / n
        a1 = math.pi * (i + 1) / n
        am = (a0 + a1) * 0.5
        r_mid = ARCH_R + 0.65
        cx, cz = math.cos(am) * r_mid, JAMB_H + math.sin(am) * r_mid
        chord = 2 * r_mid * math.sin((a1 - a0) * 0.5) + 0.08
        U.add_box(bm, (chord, DEPTH + 0.4, 1.3), (cx, 0, cz), (0, -math.degrees(am) + 90.0, 0), bevel=0.05, mat_idx=1 if i % 2 else 0)
    # Tường vòm giữa 2 tháp: tấm đá khoét lỗ nửa tròn (đa giác lõm) rồi đùn theo Y
    top_z = JAMB_H + ARCH_R + 3.4
    prof = [(half, JAMB_H)]
    for i in range(1, 16):
        a = math.pi * i / 16
        prof.append((math.cos(a) * ARCH_R, JAMB_H + math.sin(a) * ARCH_R))
    prof += [(-half, JAMB_H), (-half, top_z), (half, top_z)]
    vs = [bm.verts.new((x, DEPTH * 0.5 - 0.15, z)) for x, z in prof]
    face = bm.faces.new(vs)
    face.material_index = 0
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=(0.0, -(DEPTH - 0.3), 0.0))
    for f in list({f for v in vs + moved for f in v.link_faces}):
        f.material_index = 0
    bmesh.ops.recalc_face_normals(bm, faces=list({f for v in vs + moved for f in v.link_faces}))
    # Gờ mái trên tường vòm + đá khóa đồng
    U.add_box(bm, (OPEN_W + 0.6, DEPTH + 0.5, 0.55), (0, 0, top_z + 0.27), bevel=0.05, mat_idx=1)
    U.add_box(bm, (1.3, DEPTH + 0.8, 1.6), (0, 0, JAMB_H + ARCH_R + 0.55), bevel=0.06, mat_idx=3)
    # Má cổng (jamb) bazan
    for sx in (-1.0, 1.0):
        U.add_box(bm, (0.7, DEPTH + 0.3, JAMB_H), (sx * (half + 0.1), 0, JAMB_H * 0.5), bevel=0.05, mat_idx=1)
    # Biển đồng 3 hốc ấn trên đỉnh vòm + đe rèn biểu tượng trên mái
    front = DEPTH * 0.5
    shield_z = JAMB_H + ARCH_R + 2.05
    U.add_box(bm, (4.6, 0.3, 1.35), (0, front + 0.05, shield_z), bevel=0.06, mat_idx=3)
    U.add_box(bm, (4.9, 0.36, 0.16), (0, front + 0.08, shield_z + 0.72), bevel=0.02, mat_idx=2)
    U.add_box(bm, (4.9, 0.36, 0.16), (0, front + 0.08, shield_z - 0.72), bevel=0.02, mat_idx=2)
    for i in range(3):
        sxp = (i - 1) * 1.35
        U.add_prism(bm, 6, 0.5, 0.5, 0.16, (sxp, front + 0.2, shield_z), (-90.0, 0, 0), bevel=0.02, mat_idx=2)
    anv_z = top_z + 0.55
    U.add_box(bm, (1.2, 1.2, 0.5), (0, 0, anv_z + 0.25), bevel=0.04, mat_idx=2)
    U.add_box(bm, (0.7, 0.9, 0.6), (0, 0, anv_z + 0.8), bevel=0.04, mat_idx=2)
    U.add_box(bm, (2.6, 1.1, 0.55), (0, 0, anv_z + 1.35), bevel=0.05, mat_idx=2)
    U.add_segment(bm, (1.3, 0, anv_z + 1.42), (2.4, 0, anv_z + 1.55), 0.3, 0.0, 6, 2)
    U.add_box(bm, (2.62, 1.12, 0.12), (0, 0, anv_z + 1.6), bevel=0.02, mat_idx=3)
    # Bậc thềm trước cổng
    for k in range(2):
        U.add_box(bm, (OPEN_W + 2.4 - k * 1.0, 1.0, 0.25), (0, front + 0.9 - k * 0.5, 0.8 + 0.125 + k * 0.25 - 0.25), bevel=0.03, mat_idx=1)
    U.new_mesh_object("Frame", bm, [m_wall, m_basalt, m_iron, m_bronze], uv_scale=0.25)

    # --- Hốc ấn (sáng theo số ấn đã thắp) ---
    for i in range(3):
        bg = bmesh.new()
        sxp = (i - 1) * 1.35
        U.add_prism(bg, 6, 0.38, 0.38, 0.1, (sxp, front + 0.32, shield_z), (-90.0, 0, 0), bevel=0.01)
        U.new_mesh_object(f"GateSocket_{i + 1}", bg, [m_glyph], uv_scale=0.5)

    # --- Dung nham: rãnh chân bệ + lò than + bồn trên tháp ---
    bl = bmesh.new()
    for sx in (-1.0, 1.0):
        cx = sx * tx
        U.add_box(bl, (1.6, 0.3, 1.5), (cx, DEPTH * 0.5 + 0.2, 1.8), bevel=0.04)
        U.add_prism(bl, 8, 0.95, 0.95, 0.2, (cx, 0, TOWER_H + 1.35), (0, 0, 22.5))
        U.add_box(bl, (WING_LEN + 0.2, 0.35, 0.14), (sx * (half + TOWER_W + WING_LEN * 0.5), DEPTH * 0.35 + 0.18, 0.86))
    U.new_mesh_object("LavaGlow", bl, [m_lava], uv_scale=0.5)

    # --- Lòng cổng tối phía sau cửa ---
    br = bmesh.new()
    U.add_box(br, (OPEN_W - 0.2, 0.3, JAMB_H + ARCH_R - 0.2), (0, -DEPTH * 0.5 + 0.2, (JAMB_H + ARCH_R) * 0.5 + 0.7))
    U.new_mesh_object("Recess", br, [m_dark], uv_scale=0.5)

    # --- 2 cánh cửa: gốc ở bản lề, khép ở mép trước lòng cổng ---
    door_w = half - 0.05
    door_y = DEPTH * 0.5 - 0.6
    for sx, name in ((-1.0, "DoorLeft"), (1.0, "DoorRight")):
        bd = bmesh.new()
        # tọa độ cục bộ: bản lề ở x = 0, cánh trải về phía tâm cổng (-sx)
        cxl = -sx * door_w * 0.5
        U.add_box(bd, (door_w, 0.35, JAMB_H - 0.9), (cxl, 0, (JAMB_H - 0.9) * 0.5 + 0.8), bevel=0.03, mat_idx=0)
        for z in (1.6, 3.6, 5.6):
            U.add_box(bd, (door_w + 0.02, 0.48, 0.32), (cxl, 0, z), bevel=0.02, mat_idx=1)
            for k in range(4):
                U.add_prism(bd, 6, 0.1, 0.07, 0.12, (cxl - sx * (k - 1.5) * door_w * 0.24, 0.24, z), (-90.0, 0, 0), mat_idx=1)
        # Thanh dọc + vòng gõ cửa
        U.add_box(bd, (0.28, 0.46, JAMB_H - 1.0), (-sx * (door_w - 0.2), 0, (JAMB_H - 1.0) * 0.5 + 0.85), bevel=0.02, mat_idx=1)
        U.add_prism(bd, 10, 0.42, 0.42, 0.1, (-sx * (door_w - 0.75), 0.24, 3.6), (-90.0, 0, 0), mat_idx=1)
        ob = U.new_mesh_object(name, bd, [m_iron, m_bronze], uv_scale=0.4)
        ob.location = Vector((sx * half, door_y, 0.0))

    U.finalize_and_export(HERE, "mountain_forge_gate")


if __name__ == "__main__":
    main()
