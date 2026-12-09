"""
Mountain Torches – 4 mẫu đuốc trang trí của Map Núi (mỗi mẫu 1 mesh, gốc = chân đuốc, cùng ở gốc toạ độ).
Ngọn lửa KHÔNG nằm trong model – Godot vẽ bằng StylizedFire, gốc lửa ghi cạnh từng hàm (z Blender = y Godot).
  - TorchPost    : cọc gỗ đóng giữa đống đá, đầu quấn vải tẩm dầu trong lồng sắt   – cao ~2.5 m, lửa (0, 0, 2.24)
  - TorchTripod  : giá sắt rèn 3 chân choãi, chảo than nhỏ                          – cao ~1.9 m, lửa (0, 0, 1.68)
  - TorchPillar  : bó cột bazan lục giác đai đồng, 2 bó đuốc chĩa chéo hai bên          – cao ~2.9 m, lửa (±0.86, 0, 2.26)
  - TorchStake   : đuốc cắm đất thấp, hơi nghiêng – đặt được ở mép Nam lối đi        – cao ~1.4 m, lửa (0.12, 0, 1.22)
"""
import math
import os
import random
import sys

import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U

STONE, BASALT, IRON, BRONZE, TIMBER, PLANK, EMBER, COAL = range(8)


def lathe(bm, profile, sides, mat_idx):
    """Mặt tròn xoay nhiều cạnh từ danh sách (bán kính, z)."""
    rings = [[bm.verts.new((math.cos(math.tau * i / sides) * r, math.sin(math.tau * i / sides) * r, z)) for i in range(sides)]
             for r, z in profile]
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], a[j], b[j], b[i])).material_index = mat_idx


def path(bm, pts, rad, sides, mat_idx):
    for i in range(len(pts) - 1):
        U.add_segment(bm, pts[i], pts[i + 1], rad[i], rad[i + 1], sides, mat_idx)


def lerp(a, b, t):
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


def rocks(bm, n, r, size, seed, mat_idx=BASALT):
    """Vòng đá chèn chân đuốc."""
    rng = random.Random(seed)
    for i in range(n):
        a = math.tau * i / n + rng.uniform(-0.25, 0.25)
        s = size * rng.uniform(0.75, 1.2)
        U.add_faceted_rock(bm, (s, s * rng.uniform(0.8, 1.1), s * 0.8), (math.cos(a) * r, math.sin(a) * r, s * 0.35),
                           subdiv=1, jitter=0.2, seed=seed * 31 + i, mat_idx=mat_idx)


def coals(bm, c, r, n, size, seed):
    rng = random.Random(seed)
    for i in range(n):
        a = i * 2.39996
        d = r * math.sqrt((i + 0.5) / n)
        s = size * rng.uniform(0.8, 1.2)
        U.add_faceted_rock(bm, (s, s, s * 0.8), (c[0] + math.cos(a) * d, c[1] + math.sin(a) * d, c[2] + rng.uniform(-0.01, 0.03)),
                           subdiv=1, jitter=0.22, seed=seed * 17 + i, mat_idx=EMBER if i % 3 == 1 else COAL)


def basket(bm, base, axis_top, r0, r1, bars, thick, curl=0.10):
    """Lồng sắt loe quanh đầu đuốc thẳng đứng: `bars` nan + 2 vòng đai."""
    h = axis_top - base[2]
    for i in range(bars):
        a = math.tau * (i + 0.5) / bars
        c, s = math.cos(a), math.sin(a)
        prof = [(r0 * 0.6, 0.0), (r0, h * 0.18), ((r0 + r1) * 0.5, h * 0.55), (r1, h * 0.92), (r1 + curl, h * 1.18)]
        path(bm, [(base[0] + c * r, base[1] + s * r, base[2] + z) for r, z in prof], [thick, thick, thick, thick, 0.006], 5, IRON)
    for t, m in ((0.30, IRON), (0.88, BRONZE)):
        r = r0 + (r1 - r0) * t
        pts = [(base[0] + math.cos(math.tau * i / 12) * r, base[1] + math.sin(math.tau * i / 12) * r, base[2] + h * t) for i in range(13)]
        path(bm, pts, [thick * 1.15] * 13, 4, m)


def wrapped_head(bm, p, q, r, turns=4):
    """Đầu đuốc quấn vải: các khoanh vải so le, trên cùng là than hồng."""
    for i in range(turns):
        a, b = lerp(p, q, i / turns), lerp(p, q, (i + 0.94) / turns)
        k = 1.0 + 0.16 * math.sin(math.pi * (i + 0.6) / turns) + (0.05 if i % 2 else 0.0)
        U.add_segment(bm, a, b, r * k * 0.92, r * k, 8, PLANK if i < turns - 1 else COAL)


def torch_post():
    bm = bmesh.new()
    U.add_prism(bm, sides=7, r_bot=0.40, r_top=0.30, height=0.14, center_bot=(0, 0, 0), bevel=0.02, mat_idx=STONE)
    rocks(bm, 7, 0.33, 0.17, 3)
    # Cọc gỗ đẽo hơi cong
    path(bm, [(0, 0, 0), (0.03, 0.01, 0.7), (-0.02, 0.0, 1.35), (0, 0, 1.96)], [0.135, 0.115, 0.105, 0.115], 7, TIMBER)
    U.add_segment(bm, (0.032, 0.01, 0.62), (0.028, 0.01, 0.72), 0.150, 0.150, 8, IRON)
    U.add_segment(bm, (-0.01, 0, 1.46), (-0.008, 0, 1.55), 0.140, 0.140, 8, BRONZE)
    # Nêm gỗ chống chân cọc
    for k in range(3):
        a = math.radians(25 + 120 * k)
        U.add_segment(bm, (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.02), (math.cos(a) * 0.09, math.sin(a) * 0.09, 0.60), 0.055, 0.045, 5, TIMBER)
    # Đầu đuốc + lồng sắt
    wrapped_head(bm, (0, 0, 1.80), (0, 0, 2.22), 0.19)
    coals(bm, (0, 0, 2.24), 0.17, 9, 0.075, 4)
    basket(bm, (0, 0, 1.78), 2.28, 0.21, 0.31, 6, 0.024)
    return bm


def torch_tripod():
    bm = bmesh.new()
    for k in range(3):
        a = math.radians(90 + 120 * k)
        c, s = math.cos(a), math.sin(a)
        prof = [(0.60, 0.045), (0.50, 0.16), (0.27, 0.70), (0.13, 1.05), (0.22, 1.38), (0.40, 1.64), (0.43, 1.82)]
        path(bm, [(c * r, s * r, z) for r, z in prof], [0.052, 0.046, 0.042, 0.044, 0.042, 0.036, 0.008], 5, IRON)
        # Bàn chân loe + đinh đồng
        U.add_segment(bm, (c * 0.54, s * 0.54, 0.04), (c * 0.72, s * 0.72, 0.03), 0.055, 0.02, 5, IRON)
        U.add_segment(bm, (c * 0.15, s * 0.15, 0.98), (c * 0.15, s * 0.15, 1.10), 0.062, 0.062, 6, BRONZE)
    # Vòng giằng dưới và cổ buộc
    pts = [(math.cos(math.tau * i / 12) * 0.335, math.sin(math.tau * i / 12) * 0.335, 0.55) for i in range(13)]
    path(bm, pts, [0.024] * 13, 4, IRON)
    U.add_prism(bm, sides=8, r_bot=0.13, r_top=0.13, height=0.12, center_bot=(0, 0, 0.98), bevel=0.015, mat_idx=BRONZE)
    U.add_segment(bm, (0, 0, 1.06), (0, 0, 1.40), 0.05, 0.07, 6, IRON)
    # Chảo than
    lathe(bm, [(0.02, 1.36), (0.20, 1.38), (0.34, 1.50), (0.41, 1.64)], 12, IRON)
    lathe(bm, [(0.40, 1.62), (0.46, 1.63), (0.47, 1.69), (0.41, 1.72), (0.35, 1.69), (0.30, 1.58), (0.02, 1.54)], 12, BRONZE)
    lathe(bm, [(0.36, 1.62), (0.18, 1.67), (0.01, 1.69)], 10, EMBER)
    coals(bm, (0, 0, 1.68), 0.32, 20, 0.085, 8)
    return bm


def torch_pillar():
    bm = bmesh.new()
    U.add_prism(bm, sides=6, r_bot=0.66, r_top=0.60, height=0.22, center_bot=(0, 0, 0), bevel=0.03, mat_idx=STONE)
    U.add_prism(bm, sides=6, r_bot=0.46, r_top=0.42, height=0.16, center_bot=(0, 0, 0.22), bevel=0.02, mat_idx=STONE)
    # Bó cột bazan lục giác mọc sát nhau, đỉnh lệch cao thấp
    U.add_prism(bm, sides=6, r_bot=0.25, r_top=0.23, height=2.45, center_bot=(0.0, 0.10, 0.34), bevel=0.02, mat_idx=BASALT)
    U.add_prism(bm, sides=6, r_bot=0.21, r_top=0.19, height=2.02, center_bot=(-0.17, -0.15, 0.34), rot_deg=(0, 0, 12), bevel=0.018, mat_idx=BASALT)
    U.add_prism(bm, sides=6, r_bot=0.20, r_top=0.18, height=1.66, center_bot=(0.19, -0.14, 0.34), rot_deg=(0, 0, -8), bevel=0.018, mat_idx=BASALT)
    for x, y, r, h in ((-0.40, 0.12, 0.15, 0.62), (0.42, 0.08, 0.16, 0.86), (0.04, -0.40, 0.15, 0.44)):
        U.add_prism(bm, sides=6, r_bot=r, r_top=r * 0.9, height=h, center_bot=(x, y, 0.2), bevel=0.015, mat_idx=BASALT)
    # Đai đồng giữ bó cột + đinh tán sắt
    U.add_prism(bm, sides=8, r_bot=0.43, r_top=0.43, height=0.17, center_bot=(0, 0, 1.44), bevel=0.02, mat_idx=BRONZE)
    for k in range(8):
        t = math.radians(22.5 + 45 * k)
        U.add_box(bm, (0.05, 0.07, 0.07), (math.cos(t) * 0.405, math.sin(t) * 0.405, 1.525), (0, 0, math.degrees(t)), mat_idx=IRON)
    for sx in (-1, 1):
        # Tay đỡ + bó đuốc chĩa chéo ra ngoài
        p, q = (sx * 0.40, 0, 1.36), (sx * 0.86, 0, 2.28)
        U.add_segment(bm, p, lerp(p, q, 0.70), 0.06, 0.09, 7, TIMBER)
        U.add_box(bm, (0.16, 0.24, 0.20), (sx * 0.46, 0, 1.53), (0, 0, 0), bevel=0.02, mat_idx=IRON)
        path(bm, [(sx * 0.18, 0, 1.92), (sx * 0.46, 0, 2.00), (sx * 0.66, 0, 1.88)], [0.035, 0.035, 0.035], 5, IRON)
        m = lerp(p, q, 0.58)
        U.add_segment(bm, m, lerp(p, q, 0.66), 0.125, 0.135, 8, BRONZE)
        wrapped_head(bm, lerp(p, q, 0.66), lerp(p, q, 0.98), 0.145, 3)
        coals(bm, (q[0], 0, q[2] - 0.02), 0.11, 6, 0.065, 12 + sx)
        # 4 nan sắt ôm đầu đuốc
        for k in range(4):
            a = math.radians(45 + 90 * k)
            off = (math.cos(a), math.sin(a))
            path(bm, [(m[0] + off[0] * 0.12, off[1] * 0.12, m[2]), (q[0] + off[0] * 0.21 - sx * 0.08, off[1] * 0.21, q[2] - 0.12),
                      (q[0] + off[0] * 0.25, off[1] * 0.25, q[2] + 0.12)], [0.022, 0.022, 0.005], 4, IRON)
    return bm


def torch_stake():
    bm = bmesh.new()
    rocks(bm, 5, 0.18, 0.13, 9)
    p, q = (0, 0, 0), (0.12, 0, 1.24)
    path(bm, [p, (0.04, 0.015, 0.45), lerp(p, q, 0.78)], [0.085, 0.07, 0.08], 6, TIMBER)
    U.add_segment(bm, lerp(p, q, 0.60), lerp(p, q, 0.67), 0.105, 0.11, 7, IRON)
    wrapped_head(bm, lerp(p, q, 0.68), lerp(p, q, 0.98), 0.135, 3)
    coals(bm, (0.12, 0, 1.22), 0.11, 6, 0.06, 21)
    return bm


def main():
    U.reset_scene()
    mats = [
        U.make_textured_material("DwarvenStone", "stone_floor_albedo.png", tint=(0.98, 0.96, 0.92, 1.0), roughness=0.82),
        U.make_textured_material("CooledBasalt", "cooled_basalt_albedo.png", tint=(0.90, 0.92, 1.0, 1.0), roughness=0.86),
        U.make_solid_material("AnvilIron", (0.24, 0.26, 0.30, 1.0), roughness=0.46, metallic=0.78),
        U.make_solid_material("ForgedBronze", (0.58, 0.41, 0.22, 1.0), roughness=0.45, metallic=0.74),
        U.make_solid_material("MiningTimber", (0.38, 0.25, 0.15, 1.0), roughness=0.85),
        U.make_solid_material("ScaffoldPlank", (0.50, 0.35, 0.21, 1.0), roughness=0.84),
        U.make_solid_material("BrazierCoalGlow", (0.85, 0.22, 0.04, 1.0), roughness=0.8,
                              emission_color=(1.0, 0.24, 0.03, 1.0), emission_strength=0.9),
        U.make_solid_material("CrackSeam", (0.14, 0.12, 0.13, 1.0), roughness=0.95),
    ]
    for name, fn in (("TorchPost", torch_post), ("TorchTripod", torch_tripod), ("TorchPillar", torch_pillar), ("TorchStake", torch_stake)):
        U.new_mesh_object(name, fn(), mats, uv_scale=0.6)
    U.finalize_and_export(HERE, "mountain_torches", ground_z=False)


if __name__ == "__main__":
    main()
