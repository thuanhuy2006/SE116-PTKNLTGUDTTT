"""
Cave Stone Dais (7.2 m diameter, 0.14 m gentle bevelled ritual octagon)
Low walkable 2-tier carved stone sanctuary platform with inlaid octagonal cyan rune ring and 8 corner bronze studs.
Sub-object:
  - StoneDais : CooledBasalt outer apron, DwarvenStone upper octagon, RuneGlow ring & ForgedBronze studs
"""
import math
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()

    m_basalt = U.make_textured_material("CooledBasalt", "cooled_basalt_albedo.png", tint=(0.90, 0.92, 1.0, 1.0), roughness=0.86)
    m_floor = U.make_textured_material("DwarvenStone", "stone_floor_albedo.png", tint=(0.99, 0.97, 0.94, 1.0), roughness=0.82)
    m_rune = U.make_solid_material(
        "RuneGlow",
        (0.32, 0.86, 0.98, 1.0),
        roughness=0.32,
        emission_color=(0.24, 0.84, 1.0, 1.0),
        emission_strength=1.5,
    )
    m_bronze = U.make_solid_material("ForgedBronze", (0.60, 0.43, 0.23, 1.0), roughness=0.42, metallic=0.76)

    bm = bmesh.new()

    # Tier 1: Outer chamfered basalt base apron (radius 3.60 -> 3.42, Z = 0.0 .. 0.07)
    U.add_prism(bm, sides=8, r_bot=3.60, r_top=3.42, height=0.07, center_bot=(0.0, 0.0, 0.0), rot_deg=(0.0, 0.0, 22.5), bevel=0.02, mat_idx=0)

    # Tier 2: Upper carved dwarven stone octagon (radius 3.05 -> 2.95, Z = 0.07 .. 0.14)
    U.add_prism(bm, sides=8, r_bot=3.05, r_top=2.95, height=0.07, center_bot=(0.0, 0.0, 0.07), rot_deg=(0.0, 0.0, 22.5), bevel=0.015, mat_idx=1)

    # Inlaid octagonal glowing rune ring strips around radius 2.25m + center medallion
    ring_r = 2.25
    for i in range(8):
        a0 = math.radians(22.5 + i * 45.0)
        a1 = math.radians(22.5 + (i + 1) * 45.0)
        mid_x = (math.cos(a0) + math.cos(a1)) * 0.5 * ring_r
        mid_y = (math.sin(a0) + math.sin(a1)) * 0.5 * ring_r
        seg_len = 2.0 * ring_r * math.sin(math.radians(22.5)) + 0.06
        rot_z = math.degrees(math.atan2(mid_y, mid_x)) + 90.0
        U.add_box(bm, (seg_len, 0.16, 0.025), (mid_x, mid_y, 0.132), (0.0, 0.0, rot_z), mat_idx=2)

    U.add_prism(bm, sides=8, r_bot=0.65, r_top=0.65, height=0.02, center_bot=(0.0, 0.0, 0.132), rot_deg=(0.0, 0.0, 22.5), mat_idx=2)

    # 8 corner bronze studs seated flush on outer rim
    for i in range(8):
        ang = math.radians(22.5 + i * 45.0)
        sx = math.cos(ang) * 2.86
        sy = math.sin(ang) * 2.86
        U.add_prism(bm, sides=6, r_bot=0.16, r_top=0.13, height=0.04, center_bot=(sx, sy, 0.125), mat_idx=3)

    U.new_mesh_object("StoneDais", bm, [m_basalt, m_floor, m_rune, m_bronze], uv_scale=0.30)

    U.finalize_and_export(HERE, "cave_stone_dais", ground_z=True)


if __name__ == "__main__":
    main()
