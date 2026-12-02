"""
Mountain Resonance Stake (~1.3 x 1.3 x 2.1 m)
Dwarven forged-iron & stone resonance anvil triggered by Hammer Hold AOE and Hammer Skill E shockwaves.
Sub-objects:
  - BasePlinth : stepped octagon dwarven stone & dark basalt pedestal with forged iron brackets
  - StakeShaft : central shock-anvil plunger shaft, welded bronze/iron tuning-prong brackets, & oversized hammer-target cap
  - RuneRing   : recessed glowing rune collar band around the upper neck (swappable/illuminable in GDScript)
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

    m_stone = U.make_textured_material(
        "StakeStone", "stone_floor_albedo.png", tint=(0.98, 0.96, 0.91, 1.0), roughness=0.84
    )
    m_basalt = U.make_textured_material(
        "StakeBasalt", "cooled_basalt_albedo.png", tint=(0.86, 0.88, 0.92, 1.0), roughness=0.88
    )
    m_iron = U.make_solid_material(
        "StakeIron", color=(0.24, 0.26, 0.30, 1.0), roughness=0.46, metallic=0.78
    )
    m_bronze = U.make_solid_material(
        "StakeBronze", color=(0.74, 0.54, 0.26, 1.0), roughness=0.38, metallic=0.82
    )
    m_rune = U.make_solid_material(
        "StakeRune",
        color=(1.0, 0.72, 0.20, 1.0),
        roughness=0.25,
        emission_color=(1.0, 0.60, 0.12, 1.0),
        emission_strength=1.9,
    )

    # 1. BasePlinth (z = 0.0 .. 0.92m, width ~1.30m)
    bm_base = bmesh.new()
    U.add_prism(bm_base, sides=8, r_bot=0.65, r_top=0.60, height=0.32, center_bot=(0, 0, 0.0), rot_deg=(0, 0, 22.5), bevel=0.02, mat_idx=1)
    U.add_prism(bm_base, sides=8, r_bot=0.52, r_top=0.45, height=0.44, center_bot=(0, 0, 0.32), rot_deg=(0, 0, 22.5), bevel=0.025, mat_idx=0)
    U.add_prism(bm_base, sides=8, r_bot=0.40, r_top=0.36, height=0.16, center_bot=(0, 0, 0.76), rot_deg=(0, 0, 22.5), bevel=0.015, mat_idx=2)
    # 4 forged iron corner brackets clamping the stone plinth
    for rot_z in (45.0, 135.0, 225.0, 315.0):
        rad = math.radians(rot_z)
        bx = math.cos(rad) * 0.45
        by = math.sin(rad) * 0.45
        U.add_box(bm_base, (0.14, 0.18, 0.54), (bx, by, 0.46), (0, 0, rot_z), bevel=0.015, mat_idx=2)
    U.new_mesh_object("BasePlinth", bm_base, [m_stone, m_basalt, m_iron], uv_scale=0.36)

    # 2. StakeShaft (z = 0.86 .. 2.10m, oversized hammer anvil cap + welded tuning prongs)
    bm_shaft = bmesh.new()
    # Lower plunger column
    U.add_prism(bm_shaft, sides=8, r_bot=0.22, r_top=0.19, height=0.64, center_bot=(0, 0, 0.86), rot_deg=(0, 0, 22.5), bevel=0.012, mat_idx=0)
    # Upper forged neck above rune ring
    U.add_prism(bm_shaft, sides=8, r_bot=0.20, r_top=0.24, height=0.24, center_bot=(0, 0, 1.54), rot_deg=(0, 0, 22.5), bevel=0.012, mat_idx=0)
    # Heavy flared anvil head & wide flat hammer-strike cap (z = 1.74 .. 2.10)
    U.add_prism(bm_shaft, sides=8, r_bot=0.24, r_top=0.48, height=0.14, center_bot=(0, 0, 1.74), rot_deg=(0, 0, 22.5), bevel=0.015, mat_idx=1)
    U.add_prism(bm_shaft, sides=8, r_bot=0.50, r_top=0.47, height=0.20, center_bot=(0, 0, 1.88), rot_deg=(0, 0, 22.5), bevel=0.02, mat_idx=1)
    # Top raised strike boss (hammer target anvil top)
    U.add_prism(bm_shaft, sides=8, r_bot=0.34, r_top=0.31, height=0.04, center_bot=(0, 0, 2.06), rot_deg=(0, 0, 22.5), bevel=0.008, mat_idx=0)
    # Left & Right welded resonance fork brackets along +/-X (strictly overlapping at every joint)
    for sign in (-1.0, 1.0):
        # Lower horizontal arm rooted cleanly inside shaft (x=0.14..0.44)
        U.add_box(bm_shaft, (0.32, 0.16, 0.14), (sign * 0.28, 0.0, 1.12), bevel=0.012, mat_idx=1)
        # Vertical tuning prong column (z=1.06..1.74)
        U.add_box(bm_shaft, (0.12, 0.15, 0.68), (sign * 0.40, 0.0, 1.40), bevel=0.012, mat_idx=0)
        # Upper bronze cap bridging prong cleanly into underside of flared anvil head (z=1.70..1.84)
        U.add_box(bm_shaft, (0.26, 0.18, 0.14), (sign * 0.34, 0.0, 1.75), bevel=0.012, mat_idx=1)
    U.new_mesh_object("StakeShaft", bm_shaft, [m_iron, m_bronze], uv_scale=0.35)

    # 3. RuneRing (z = 1.42 .. 1.60m, glowing collar + 4 directional rune emblems)
    bm_rune = bmesh.new()
    U.add_prism(bm_rune, sides=8, r_bot=0.235, r_top=0.235, height=0.16, center_bot=(0, 0, 1.42), rot_deg=(0, 0, 22.5), bevel=0.01, mat_idx=0)
    for ang_z in (0.0, 90.0, 180.0, 270.0):
        rad = math.radians(ang_z)
        rx = math.cos(rad) * 0.245
        ry = math.sin(rad) * 0.245
        U.add_box(bm_rune, (0.08, 0.11, 0.22), (rx, ry, 1.50), (0, 0, ang_z), bevel=0.008, mat_idx=0)
    U.new_mesh_object("RuneRing", bm_rune, [m_rune], uv_scale=0.40)

    U.finalize_and_export(HERE, "mountain_resonance_stake")


if __name__ == "__main__":
    main()
