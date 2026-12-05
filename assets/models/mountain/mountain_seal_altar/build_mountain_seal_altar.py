"""
Đài Phong Ấn (~13.6 x 13.6 x 6.9 m) – nơi giam boss bóng tối ở Tiền Sảnh Lò Rèn (thay Đại Cổng 2 cánh).
Boss (`mountain_shadow_boss.glb`) đặt ở gốc (0, 0, mặt đài DECK_Z) – các xích nối đúng vào vai / lưng boss.
Quy ước kit: +Z lên, mặt trước +Y (Godot quay 180° để nhìn về phía Nam), đáy z = 0.
Object con (Godot điều khiển riêng):
  - Dais          : đài đá 3 tầng 12 cạnh + viền đồng
  - SealCircle    : vòng phù phép tím trên mặt đài (phong ấn của bọn xâm chiếm – tắt khi vỡ ấn)
  - Pillar_1..3   : 3 trụ ấn (1 = trái/Tây, 2 = sau/Bắc, 3 = phải/Đông)
  - SealGlyph_1..3: ấn ký trên mặt trước mỗi trụ (material SealGlyph – Godot bật sáng khi ấn được thắp)
  - Chain_1..3    : xích từ trụ tới boss (vỡ tung khi thắp đủ 3 ấn)
  - PrisonCrystals: các mũi tinh thể tím quây quanh boss (vỡ khi boss thoát)
"""
import math
import os
import sys

import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U

DECK_Z = 1.05
# Vị trí trụ (x, y) và điểm xích bám vào boss (theo mô hình boss, cộng DECK_Z)
PILLARS = [
    ((-5.0, 1.8), (-1.25, 0.55, 2.85)),
    ((0.0, -5.3), (0.0, -0.95, 3.15)),
    ((5.0, 1.8), (1.25, 0.55, 2.85)),
]


def main():
    U.reset_scene()

    m_stone = U.make_textured_material("AltarStone", "stone_floor_albedo.png", tint=(0.95, 0.93, 0.9, 1.0), roughness=0.86)
    m_basalt = U.make_textured_material("AltarBasalt", "cooled_basalt_albedo.png", tint=(0.82, 0.84, 0.9, 1.0), roughness=0.9)
    m_wall = U.make_textured_material("AltarWall", "stone_wall_albedo.png", tint=(0.92, 0.9, 0.88, 1.0), roughness=0.86)
    m_bronze = U.make_solid_material("AltarBronze", color=(0.70, 0.50, 0.24, 1.0), roughness=0.38, metallic=0.82)
    m_iron = U.make_solid_material("AltarIron", color=(0.22, 0.23, 0.27, 1.0), roughness=0.45, metallic=0.8)
    m_purple = U.make_solid_material(
        "SealCirclePurple", color=(0.62, 0.25, 0.95, 1.0), roughness=0.3,
        emission_color=(0.58, 0.2, 1.0, 1.0), emission_strength=2.2,
    )
    m_crystal = U.make_solid_material(
        "PrisonCrystal", color=(0.26, 0.10, 0.38, 1.0), roughness=0.18, metallic=0.1,
        emission_color=(0.42, 0.12, 0.7, 1.0), emission_strength=0.6,
    )
    m_glyph = U.make_solid_material(
        "SealGlyph", color=(0.45, 0.95, 1.0, 1.0), roughness=0.25,
        emission_color=(0.32, 0.9, 1.0, 1.0), emission_strength=2.6,
    )

    # --- Đài 3 tầng ---
    bm = bmesh.new()
    U.add_prism(bm, 12, 6.8, 6.6, 0.4, (0, 0, 0.0), (0, 0, 15.0), bevel=0.03, mat_idx=1)
    U.add_prism(bm, 12, 6.0, 5.85, 0.35, (0, 0, 0.4), (0, 0, 15.0), bevel=0.03, mat_idx=0)
    U.add_prism(bm, 12, 4.4, 4.3, 0.3, (0, 0, 0.75), (0, 0, 15.0), bevel=0.03, mat_idx=0)
    # Bậc lên mặt trước (+Y)
    for k in range(2):
        U.add_box(bm, (3.2 - k * 0.4, 0.55, 0.35), (0.0, 6.65 - k * 0.55 + 0.25, 0.175 + k * 0.35), bevel=0.02, mat_idx=0)
    U.new_mesh_object("Dais", bm, [m_stone, m_basalt, m_bronze], uv_scale=0.3)

    # --- Vòng phù phép tím ---
    bc = bmesh.new()
    for r, n, w in ((3.6, 36, 0.09), (2.9, 30, 0.06)):
        for i in range(n):
            a0 = 2 * math.pi * i / n
            a1 = 2 * math.pi * (i + 1) / n
            p0 = Vector((math.cos(a0) * r, math.sin(a0) * r, DECK_Z + 0.02))
            p1 = Vector((math.cos(a1) * r, math.sin(a1) * r, DECK_Z + 0.02))
            U.add_segment(bc, p0, p1, w, w, 4)
    # Tam giác nối 3 hướng trụ + ký tự nhỏ
    tri = [Vector((PILLARS[i][0][0], PILLARS[i][0][1], 0.0)).normalized() * 3.6 + Vector((0, 0, DECK_Z + 0.02)) for i in range(3)]
    for i in range(3):
        U.add_segment(bc, tri[i], tri[(i + 1) % 3], 0.05, 0.05, 4)
    for i in range(12):
        a = 2 * math.pi * i / 12 + 0.13
        c = Vector((math.cos(a) * 3.25, math.sin(a) * 3.25, DECK_Z + 0.02))
        U.add_box(bc, (0.18, 0.05, 0.03), tuple(c), (0, 0, math.degrees(a) + 45.0))
    U.new_mesh_object("SealCircle", bc, [m_purple], uv_scale=0.5)

    # --- 3 trụ ấn + ấn ký + xích ---
    for idx, ((px, py), anchor) in enumerate(PILLARS, start=1):
        bp = bmesh.new()
        base_z = 0.75
        U.add_box(bp, (1.7, 1.7, 0.55), (px, py, base_z + 0.275), bevel=0.05, mat_idx=1)
        U.add_prism(bp, 4, 0.82, 0.6, 5.0, (px, py, base_z + 0.55), (0, 0, 45.0), bevel=0.04, mat_idx=0)
        for bz in (base_z + 1.6, base_z + 4.65):
            U.add_prism(bp, 4, 0.8 - (bz - base_z) * 0.035, 0.78 - (bz - base_z) * 0.035, 0.22, (px, py, bz), (0, 0, 45.0), bevel=0.02, mat_idx=2)
        U.add_prism(bp, 4, 0.72, 0.05, 0.9, (px, py, base_z + 5.55), (0, 0, 45.0), bevel=0.02, mat_idx=1)
        # Khung sắt lục giác quanh ấn ký (mặt trước +Y)
        front_y = py + 0.46
        U.add_prism(bp, 6, 0.5, 0.5, 0.1, (px, front_y, base_z + 3.45), (-90.0, 0, 0), bevel=0.01, mat_idx=3)
        # Vòng xích bám trên trụ (phía boss)
        to_boss = (Vector((0, 0, 0)) - Vector((px, py, 0))).normalized()
        ring_c = Vector((px, py, base_z + 2.7)) + to_boss * 0.55
        U.add_prism(bp, 8, 0.2, 0.2, 0.12, tuple(ring_c), (90.0, 0, math.degrees(math.atan2(to_boss.y, to_boss.x)) + 90.0), mat_idx=3)
        # Số ấn bằng sắt nổi trên đĩa ấn ký: I, II, III
        for k in range(idx):
            ox = (k - (idx - 1) * 0.5) * 0.17
            U.add_box(bp, (0.08, 0.07, 0.44), (px + ox, front_y + 0.2, base_z + 3.45), bevel=0.012, mat_idx=3)
        U.new_mesh_object(f"Pillar_{idx}", bp, [m_wall, m_basalt, m_bronze, m_iron], uv_scale=0.32)

        bg = bmesh.new()
        U.add_prism(bg, 6, 0.38, 0.38, 0.1, (px, front_y + 0.04, base_z + 3.45), (-90.0, 0, 0), bevel=0.01)
        U.new_mesh_object(f"SealGlyph_{idx}", bg, [m_glyph], uv_scale=0.5)

        bch = bmesh.new()
        boss_pt = Vector(anchor) + Vector((0, 0, DECK_Z))
        U.add_chain(bch, ring_c + to_boss * 0.15, boss_pt, link_len=0.36, thick=0.05)
        U.new_mesh_object(f"Chain_{idx}", bch, [m_iron], uv_scale=0.5)

    # --- Tinh thể tím quây quanh boss (chừa mặt trước) ---
    bx = bmesh.new()
    for i, deg in enumerate((10, 35, 145, 170, 200, 235, 270, 305, 335)):
        a = math.radians(deg)
        r = 3.1 + (i % 3) * 0.25
        base = Vector((math.cos(a) * r, math.sin(a) * r, DECK_Z - 0.05))
        h = 1.3 + (i * 37 % 7) * 0.18
        tip = base + Vector((-math.cos(a) * 0.45, -math.sin(a) * 0.45, h))
        U.add_segment(bx, base, tip, 0.32, 0.0, 6)
        U.add_segment(bx, base + Vector((math.sin(a) * 0.3, -math.cos(a) * 0.3, 0)), base + Vector((math.sin(a) * 0.45, -math.cos(a) * 0.45, h * 0.55)), 0.18, 0.0, 6)
    U.new_mesh_object("PrisonCrystals", bx, [m_crystal], uv_scale=0.5)

    U.finalize_and_export(HERE, "mountain_seal_altar")


if __name__ == "__main__":
    main()
