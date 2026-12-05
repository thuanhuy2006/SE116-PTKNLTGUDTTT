"""
Boss bóng tối bị phong ấn (TẠM – chờ model boss Núi thật), ~4.4 m khi ngồi thụp, sải cánh ~9 m.
Dáng: quái thú có cánh ngồi khom, hai tay chống đất, đầu cúi, sừng vuốt ngược, mắt + lõi ngực tím phát sáng.
Quy ước kit: +Z lên, mặt trước +Y (Godot đặt quay 180° để nhìn về phía Nam), chân ở z = 0.
Object con (Godot điều khiển riêng):
  - Body  : thân, đầu, tay, chân, đuôi (gốc 0,0,0)
  - WingL / WingR : cánh – gốc object ở khớp vai để vỗ / dang cánh (xoay quanh trục Y Blender)
  - Glow  : mắt + gân sáng + lõi ngực (material ShadowGlow – đổi cường độ trong Godot)
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U

SHOULDER = Vector((0.0, -0.35, 3.05))


def main():
    U.reset_scene()

    m_hide = U.make_solid_material("ShadowHide", color=(0.055, 0.045, 0.075, 1.0), roughness=0.62, metallic=0.1)
    m_plate = U.make_solid_material("ShadowPlate", color=(0.13, 0.10, 0.17, 1.0), roughness=0.45, metallic=0.35)
    m_horn = U.make_solid_material("ShadowHorn", color=(0.30, 0.27, 0.32, 1.0), roughness=0.5)
    m_mem = U.make_solid_material("WingMembrane", color=(0.16, 0.07, 0.22, 1.0), roughness=0.7)
    m_glow = U.make_solid_material(
        "ShadowGlow", color=(0.82, 0.45, 1.0, 1.0), roughness=0.3,
        emission_color=(0.70, 0.28, 1.0, 1.0), emission_strength=2.4,
    )

    bm = bmesh.new()
    # --- Thân: ngực gồ ra trước, lưng khom, hông ngồi thấp ---
    U.add_faceted_rock(bm, (1.05, 0.95, 0.95), (0.0, 0.05, 1.25), subdiv=2, jitter=0.12, seed=3, flatten_bottom=True, mat_idx=0)  # hông
    U.add_faceted_rock(bm, (1.25, 1.05, 1.15), (0.0, 0.35, 2.45), subdiv=2, jitter=0.14, seed=7, flatten_bottom=False, mat_idx=0)  # ngực
    U.add_faceted_rock(bm, (0.95, 0.85, 0.7), (0.0, -0.35, 3.05), subdiv=1, jitter=0.12, seed=11, flatten_bottom=False, mat_idx=1)  # lưng gù
    # Tấm giáp ngực + gai lưng
    for i, z in enumerate((2.0, 2.45, 2.9)):
        U.add_box(bm, (1.1 - i * 0.18, 0.28, 0.32), (0.0, 1.25 - i * 0.06, z), (12.0, 0, 0), bevel=0.05, mat_idx=1)
    for i in range(5):
        t = i / 4.0
        base = Vector((0.0, -0.55 - t * 0.55, 3.55 - t * 1.6))
        U.add_segment(bm, base, base + Vector((0.0, -0.55, 0.45 - t * 0.2)), 0.2 - t * 0.06, 0.0, 4, 2)
    # Cổ + đầu cúi ra trước
    neck0 = Vector((0.0, 0.75, 3.15))
    head = Vector((0.0, 1.55, 3.25))
    U.add_segment(bm, neck0, head, 0.48, 0.38, 6, 0)
    U.add_faceted_rock(bm, (0.55, 0.72, 0.48), (head.x, head.y + 0.15, head.z), subdiv=1, jitter=0.1, seed=19, flatten_bottom=False, mat_idx=1)
    U.add_box(bm, (0.62, 0.7, 0.2), (0.0, head.y + 0.55, head.z - 0.32), (-14.0, 0, 0), bevel=0.04, mat_idx=0)  # hàm dưới
    for sx in (-1.0, 1.0):
        # Sừng chính vuốt ngược + sừng phụ
        h0 = Vector((sx * 0.32, head.y - 0.05, head.z + 0.3))
        h1 = h0 + Vector((sx * 0.55, -0.65, 0.55))
        h2 = h1 + Vector((sx * 0.2, -0.75, 0.05))
        U.add_segment(bm, h0, h1, 0.17, 0.11, 5, 2)
        U.add_segment(bm, h1, h2, 0.11, 0.0, 5, 2)
        U.add_segment(bm, h0 + Vector((sx * 0.1, 0.3, -0.25)), h0 + Vector((sx * 0.62, 0.0, -0.2)), 0.09, 0.0, 4, 2)
        # Răng nanh
        U.add_segment(bm, Vector((sx * 0.2, head.y + 0.78, head.z - 0.2)), Vector((sx * 0.2, head.y + 0.82, head.z - 0.55)), 0.06, 0.0, 4, 2)

    # --- Tay: vai → khuỷu → cổ tay chống đất phía trước, 3 vuốt ---
    for sx in (-1.0, 1.0):
        sh = Vector((sx * 1.15, 0.55, 2.75))
        el = Vector((sx * 1.75, 1.05, 1.55))
        wr = Vector((sx * 1.55, 1.75, 0.35))
        U.add_segment(bm, sh, el, 0.42, 0.32, 6, 0)
        U.add_segment(bm, el, wr, 0.32, 0.26, 6, 0)
        U.add_faceted_rock(bm, (0.48, 0.42, 0.4), sh + Vector((sx * 0.1, 0.0, 0.15)), subdiv=1, jitter=0.1, seed=23, flatten_bottom=False, mat_idx=1)  # giáp vai
        U.add_box(bm, (0.55, 0.6, 0.32), (wr.x, wr.y + 0.1, 0.2), bevel=0.05, mat_idx=0)  # bàn tay
        for k in (-1, 0, 1):
            c0 = Vector((wr.x + k * 0.2, wr.y + 0.35, 0.22))
            U.add_segment(bm, c0, c0 + Vector((k * 0.08, 0.42, -0.16)), 0.08, 0.0, 4, 2)
        # Chân sau co: đùi → gối → bàn chân
        hip = Vector((sx * 0.85, -0.25, 1.2))
        knee = Vector((sx * 1.45, 0.45, 0.95))
        foot = Vector((sx * 1.25, -0.2, 0.12))
        U.add_segment(bm, hip, knee, 0.55, 0.36, 6, 0)
        U.add_segment(bm, knee, foot, 0.34, 0.24, 6, 0)
        U.add_box(bm, (0.5, 0.75, 0.24), (foot.x, foot.y + 0.2, 0.12), bevel=0.04, mat_idx=0)
        for k in (-1, 1):
            c0 = Vector((foot.x + k * 0.16, foot.y + 0.55, 0.15))
            U.add_segment(bm, c0, c0 + Vector((0.0, 0.3, -0.1)), 0.07, 0.0, 4, 2)

    # --- Đuôi cuộn quanh hông bên phải ---
    pts = [Vector((0.0, -0.9, 0.9)), Vector((0.9, -1.6, 0.5)), Vector((2.0, -1.4, 0.3)), Vector((2.6, -0.3, 0.25)), Vector((2.4, 0.8, 0.22))]
    for i in range(len(pts) - 1):
        r0 = 0.42 * (1.0 - i / len(pts)) + 0.06
        r1 = 0.42 * (1.0 - (i + 1) / len(pts)) + 0.06
        U.add_segment(bm, pts[i], pts[i + 1], r0, r1, 6, 0)
    U.add_segment(bm, pts[-1], pts[-1] + Vector((0.1, 0.55, 0.25)), 0.2, 0.0, 4, 2)  # mũi đuôi
    U.new_mesh_object("Body", bm, [m_hide, m_plate, m_horn], uv_scale=0.4)

    # --- Gân sáng + mắt + lõi ngực ---
    bg = bmesh.new()
    for sx in (-1.0, 1.0):
        U.add_box(bg, (0.2, 0.08, 0.09), (sx * 0.2, head.y + 0.62, head.z + 0.08), (0, 0, sx * -18.0), bevel=0.01)
    U.add_faceted_rock(bg, (0.36, 0.2, 0.36), (0.0, 1.33, 2.5), subdiv=1, jitter=0.05, seed=31, flatten_bottom=False)
    veins = [((0.0, 1.32, 2.5), (0.55, 1.12, 2.95)), ((0.0, 1.32, 2.5), (-0.6, 1.1, 2.1)), ((0.0, 1.32, 2.5), (0.35, 1.18, 1.85)),
             ((0.55, 1.12, 2.95), (1.0, 0.75, 3.05)), ((-0.6, 1.1, 2.1), (-1.15, 0.7, 2.4))]
    for a, b in veins:
        U.add_segment(bg, a, b, 0.05, 0.03, 4)
    U.new_mesh_object("Glow", bg, [m_glow], uv_scale=0.5)

    # --- Cánh: gốc object ở vai; xương cánh + màng (nửa gập, chĩa lên sau) ---
    for side, name in ((-1.0, "WingL"), (1.0, "WingR")):
        bw = bmesh.new()
        root = Vector((0.0, 0.0, 0.0))
        elbow = Vector((side * 1.6, -0.55, 1.45))
        wrist = Vector((side * 3.2, -0.85, 2.1))
        U.add_segment(bw, root, elbow, 0.24, 0.18, 6, 0)
        U.add_segment(bw, elbow, wrist, 0.18, 0.12, 6, 0)
        U.add_segment(bw, wrist, wrist + Vector((side * 0.15, 0.25, 0.55)), 0.11, 0.0, 4, 2)  # vuốt đầu cánh
        tips = [Vector((side * 4.4, -1.2, 1.2)), Vector((side * 4.0, -1.35, -0.15)), Vector((side * 2.9, -1.25, -1.05)), Vector((side * 1.6, -0.95, -1.3))]
        for t in tips:
            U.add_segment(bw, wrist, t, 0.08, 0.03, 5, 0)
        # Màng: các tam giác nối xương (2 mặt – dày 0.04 để không bị khuất khi cull)
        ring = [elbow, wrist] + tips + [Vector((side * 0.55, -0.45, -0.55))]
        for off in (0.025, -0.025):
            vs = [bw.verts.new(p + Vector((0.0, off, 0.0))) for p in ring]
            for i in range(1, len(vs) - 1):
                if i == 1:
                    continue
                try:
                    f = bw.faces.new((vs[1], vs[i], vs[i + 1]) if off > 0 else (vs[1], vs[i + 1], vs[i]))
                    f.material_index = 1
                except ValueError:
                    pass
            f = bw.faces.new((vs[0], vs[1], vs[-1]) if off > 0 else (vs[0], vs[-1], vs[1]))
            f.material_index = 1
            vr = bw.verts.new(root + Vector((0.0, off, 0.0)))
            f = bw.faces.new((vr, vs[0], vs[-1]) if off > 0 else (vr, vs[-1], vs[0]))
            f.material_index = 1
        ob = U.new_mesh_object(name, bw, [m_hide, m_mem, m_horn], uv_scale=0.4)
        ob.location = SHOULDER + Vector((side * 0.75, 0.0, 0.0))

    U.finalize_and_export(HERE, "mountain_shadow_boss")


if __name__ == "__main__":
    main()
