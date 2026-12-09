"""
Mountain Fire Brazier (~1.8 x 1.8 x 1.75 m) – chậu lửa trang trí của Map Núi.
Bệ đá bát giác 2 bậc, trụ bazan thắt eo đai đồng, 4 càng sắt rèn đỡ chậu sắt miệng HỞ viền đồng đinh tán,
trong chậu là than đá xen than hồng. Ngọn lửa KHÔNG nằm trong model – Godot vẽ bằng StylizedFire (gốc lửa z = 1.5).
Sub-object:
  - FireBrazier : toàn bộ (1 mesh, 6 vật liệu dùng chung bảng của tools/build_mountain_object_scenes.gd)
"""
import math
import os
import random
import sys

import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U

STONE, BASALT, IRON, BRONZE, EMBER, COAL = range(6)


def lathe(bm, profile, sides, mat_idx, rot_deg=0.0):
    """Mặt tròn xoay nhiều cạnh từ danh sách (bán kính, z)."""
    rings = []
    for r, z in profile:
        rings.append([bm.verts.new((math.cos(math.radians(rot_deg) + math.tau * i / sides) * r,
                                    math.sin(math.radians(rot_deg) + math.tau * i / sides) * r, z)) for i in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            f = bm.faces.new((a[i], a[j], b[j], b[i]))
            f.material_index = mat_idx
    return rings


def main():
    U.reset_scene()
    mats = [
        U.make_textured_material("DwarvenStone", "stone_floor_albedo.png", tint=(0.98, 0.96, 0.92, 1.0), roughness=0.82),
        U.make_textured_material("CooledBasalt", "cooled_basalt_albedo.png", tint=(0.90, 0.92, 1.0, 1.0), roughness=0.86),
        U.make_solid_material("AnvilIron", (0.24, 0.26, 0.30, 1.0), roughness=0.46, metallic=0.78),
        U.make_solid_material("ForgedBronze", (0.58, 0.41, 0.22, 1.0), roughness=0.45, metallic=0.74),
        U.make_solid_material("BrazierCoalGlow", (0.85, 0.22, 0.04, 1.0), roughness=0.8,
                              emission_color=(1.0, 0.24, 0.03, 1.0), emission_strength=0.9),
        U.make_solid_material("CrackSeam", (0.14, 0.12, 0.13, 1.0), roughness=0.95),
    ]
    bm = bmesh.new()

    # Bệ đá 2 bậc + đế bazan
    U.add_prism(bm, sides=8, r_bot=0.80, r_top=0.76, height=0.20, center_bot=(0, 0, 0), bevel=0.025, mat_idx=STONE)
    U.add_prism(bm, sides=8, r_bot=0.62, r_top=0.56, height=0.18, center_bot=(0, 0, 0.20), bevel=0.02, mat_idx=STONE)
    # Trụ bazan thắt eo, 2 đai đồng
    U.add_prism(bm, sides=8, r_bot=0.42, r_top=0.27, height=0.36, center_bot=(0, 0, 0.38), mat_idx=BASALT)
    U.add_prism(bm, sides=8, r_bot=0.32, r_top=0.32, height=0.09, center_bot=(0, 0, 0.72), bevel=0.015, mat_idx=BRONZE)
    U.add_prism(bm, sides=8, r_bot=0.27, r_top=0.40, height=0.26, center_bot=(0, 0, 0.81), mat_idx=BASALT)

    # Chậu sắt: vỏ ngoài → vành → lòng chậu (hở miệng)
    sides = 16
    lathe(bm, [(0.02, 1.02), (0.36, 1.04), (0.60, 1.16), (0.78, 1.36), (0.83, 1.50)], sides, IRON)
    lathe(bm, [(0.74, 1.52), (0.68, 1.42), (0.50, 1.32), (0.02, 1.30)], sides, IRON)
    # Vành đồng loe + đinh tán
    lathe(bm, [(0.82, 1.47), (0.90, 1.49), (0.92, 1.57), (0.84, 1.62), (0.75, 1.59), (0.73, 1.50)], sides, BRONZE)
    for i in range(16):
        a = math.tau * (i + 0.5) / 16
        U.add_box(bm, (0.055, 0.055, 0.04), (math.cos(a) * 0.835, math.sin(a) * 0.835, 1.625), (0, 0, math.degrees(a)), mat_idx=IRON)

    # 4 càng sắt rèn: từ bệ cong ra ôm chậu, đầu móc cuộn ra ngoài ngay dưới vành
    for k in range(4):
        a = math.radians(45 + 90 * k)
        c, s = math.cos(a), math.sin(a)
        pts = [(0.60, 0.36), (0.50, 0.56), (0.48, 0.78), (0.60, 1.02), (0.80, 1.22), (0.95, 1.42), (1.00, 1.60), (0.94, 1.76)]
        rad = [0.075, 0.065, 0.06, 0.065, 0.07, 0.065, 0.05, 0.008]
        for i in range(len(pts) - 1):
            p, q = pts[i], pts[i + 1]
            U.add_segment(bm, (c * p[0], s * p[0], p[1]), (c * q[0], s * q[0], q[1]), rad[i], rad[i + 1], 5, IRON)
        U.add_box(bm, (0.20, 0.20, 0.10), (c * 0.60, s * 0.60, 0.40), (0, 0, math.degrees(a)), bevel=0.015, mat_idx=IRON)
        U.add_box(bm, (0.09, 0.17, 0.13), (c * 0.80, s * 0.80, 1.28), (0, 0, math.degrees(a)), bevel=0.012, mat_idx=BRONZE)

    # Lớp than hồng phẳng + than đá gồ ghề xen kẽ
    lathe(bm, [(0.70, 1.44), (0.36, 1.50), (0.02, 1.53)], 12, EMBER)
    rng = random.Random(5)
    for i in range(46):
        a = i * 2.39996
        r = 0.66 * math.sqrt((i + 0.5) / 46)
        rr = rng.uniform(0.085, 0.14)
        U.add_faceted_rock(bm, (rr, rr * rng.uniform(0.8, 1.1), rr * 0.75),
                           (math.cos(a) * r, math.sin(a) * r, 1.535 - 0.11 * (r / 0.66) ** 2 + rng.uniform(-0.01, 0.03)),
                           subdiv=1, jitter=0.22, seed=20 + i, mat_idx=EMBER if i % 5 == 1 else COAL)

    U.new_mesh_object("FireBrazier", bm, mats, uv_scale=0.6)
    U.finalize_and_export(HERE, "mountain_fire_brazier", ground_z=True)


if __name__ == "__main__":
    main()
