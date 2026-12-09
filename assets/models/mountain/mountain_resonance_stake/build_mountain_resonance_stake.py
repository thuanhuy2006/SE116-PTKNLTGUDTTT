"""
Cọc Cộng Hưởng (~1.2 x 1.2 x 1.95 m) – bản đơn giản: cột đá vuông + nắp sắt để Búa đập.
Đánh thường bằng Búa: sáng 6 s; ấn giữ (vòng sóng búa): sáng luôn. Đủ 3 cọc một cụm thì khóa sáng.
Vừa lọt hốc cây cổ thụ (hốc rộng ~3,2 m, cao 4 m) – Ấn 1 đặt cọc trong hốc.
Quy ước kit: +Z lên, mặt trước +Y, đáy z = 0.
Object con (tên giữ nguyên – mountain_resonance_stake.gd / build_mountain_object_scenes.gd dùng):
  - BasePlinth : bệ đá bazan 2 bậc vuông
  - StakeShaft : cột đá vuông thon + đai sắt chân + nắp sắt dày (chỗ Búa đập)
  - RuneRing   : đai rune phát sáng quanh cổ cột + 1 ký hiệu thoi ở mặt trước (Godot đổi độ sáng)
"""
import os
import sys

import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()

    m_stone = U.make_textured_material(
        "StakeStone", "stone_floor_albedo.png", tint=(0.98, 0.96, 0.91, 1.0), roughness=0.84
    )
    m_basalt = U.make_textured_material(
        "StakeBasalt", "cooled_basalt_albedo.png", tint=(0.86, 0.88, 0.92, 1.0), roughness=0.88
    )
    m_iron = U.make_solid_material("StakeIron", color=(0.24, 0.26, 0.30, 1.0), roughness=0.46, metallic=0.78)
    m_rune = U.make_solid_material(
        "StakeRune", color=(1.0, 0.72, 0.20, 1.0), roughness=0.25,
        emission_color=(1.0, 0.60, 0.12, 1.0), emission_strength=1.9,
    )

    # 1. Bệ bazan 2 bậc (z 0 .. 0.5)
    bb = bmesh.new()
    U.add_prism(bb, 4, 0.82, 0.78, 0.24, (0, 0, 0.0), (0, 0, 45.0), bevel=0.03, mat_idx=0)
    U.add_prism(bb, 4, 0.62, 0.58, 0.26, (0, 0, 0.24), (0, 0, 45.0), bevel=0.03, mat_idx=0)
    U.new_mesh_object("BasePlinth", bb, [m_basalt], uv_scale=0.36)

    # 2. Cột đá vuông thon + đai sắt chân + nắp sắt (z 0.5 .. 1.95)
    bs = bmesh.new()
    U.add_prism(bs, 4, 0.36, 0.30, 1.18, (0, 0, 0.5), (0, 0, 45.0), bevel=0.025, mat_idx=0)
    U.add_prism(bs, 4, 0.40, 0.40, 0.12, (0, 0, 0.56), (0, 0, 45.0), bevel=0.012, mat_idx=1)      # đai chân
    U.add_prism(bs, 4, 0.33, 0.50, 0.08, (0, 0, 1.66), (0, 0, 45.0), bevel=0.01, mat_idx=1)       # loe đỡ nắp
    U.add_prism(bs, 4, 0.52, 0.50, 0.21, (0, 0, 1.74), (0, 0, 45.0), bevel=0.025, mat_idx=1)      # nắp sắt
    U.new_mesh_object("StakeShaft", bs, [m_stone, m_iron], uv_scale=0.35)

    # 3. Đai rune quanh cổ cột (z 1.34 .. 1.46) + thoi rune ở mặt trước (+Y)
    br = bmesh.new()
    U.add_prism(br, 4, 0.335, 0.33, 0.12, (0, 0, 1.34), (0, 0, 45.0), mat_idx=0)
    U.add_box(br, (0.16, 0.04, 0.16), (0, 0.235, 1.02), (0, 45.0, 0), mat_idx=0)
    U.add_box(br, (0.05, 0.03, 0.18), (0, 0.24, 0.80), mat_idx=0)
    U.add_box(br, (0.05, 0.03, 0.18), (0, 0.23, 1.22), mat_idx=0)
    U.new_mesh_object("RuneRing", br, [m_rune], uv_scale=0.40)

    U.finalize_and_export(HERE, "mountain_resonance_stake")


if __name__ == "__main__":
    main()
