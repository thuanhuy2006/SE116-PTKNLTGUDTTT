"""
4. Crystal Reflector Pillar (~2.2 x 3.2 x 2.2 m)
Circular Dwarven stone turntable pedestal + rotating cyan-purple crystal prism for Cave light-beam puzzles.
Sub-objects:
  - PedestalBase   : stepped octagonal stone turntable base
  - TurntablePivot : rotating ring + claw mount + angled glowing crystal prism (front +Y = bounce output direction)
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_stone = U.make_textured_material("PedestalStone", "stone_floor_albedo.png", tint=(0.86, 0.90, 0.98, 1.0), roughness=0.82)
    m_bronze = U.make_solid_material("TurntableMetal", color=(0.54, 0.42, 0.28, 1.0), roughness=0.45, metallic=0.72)
    m_crystal = U.make_solid_material(
        "GlowingCrystal",
        color=(0.45, 0.78, 1.0, 1.0),
        roughness=0.18,
        metallic=0.1,
        emission_color=(0.42, 0.55, 1.0, 1.0),
        emission_strength=1.8,
    )
    m_amethyst = U.make_solid_material(
        "CrystalCore",
        color=(0.68, 0.36, 0.96, 1.0),
        roughness=0.2,
        emission_color=(0.65, 0.30, 0.98, 1.0),
        emission_strength=1.6,
    )

    # 1. PedestalBase
    bm_base = bmesh.new()
    U.add_prism(bm_base, sides=8, r_bot=1.10, r_top=1.02, height=0.28, center_bot=(0, 0, 0.0), bevel=0.03, mat_idx=0)
    U.add_prism(bm_base, sides=8, r_bot=0.90, r_top=0.84, height=0.24, center_bot=(0, 0, 0.28), bevel=0.02, mat_idx=0)
    U.add_prism(bm_base, sides=8, r_bot=0.78, r_top=0.78, height=0.12, center_bot=(0, 0, 0.52), bevel=0.01, mat_idx=1)
    U.new_mesh_object("PedestalBase", bm_base, [m_stone, m_bronze], uv_scale=0.45)

    # 2. TurntablePivot (faces +Y in Blender)
    bm_pivot = bmesh.new()
    U.add_prism(bm_pivot, sides=8, r_bot=0.72, r_top=0.68, height=0.22, center_bot=(0, 0, 0.64), bevel=0.02, mat_idx=0)
    # Metal pointer arrow on turntable rim pointing toward +Y
    U.add_box(bm_pivot, (0.20, 0.42, 0.14), (0.0, 0.62, 0.76), bevel=0.02, mat_idx=1)
    # 4 metal claw brackets cradling crystal base
    for ang_deg in (45, 135, 225, 315):
        import math
        rad = math.radians(ang_deg)
        U.add_box(bm_pivot, (0.16, 0.22, 0.56), (math.sin(rad) * 0.48, math.cos(rad) * 0.48, 1.08), (0, 0, -ang_deg), bevel=0.02, mat_idx=1)
    # Tall faceted crystal prism tilted slightly to catch ceiling light & reflect forward (+Y)
    U.add_prism(bm_pivot, sides=6, r_bot=0.44, r_top=0.36, height=1.65, center_bot=(0, -0.05, 0.86), rot_deg=(10, 0, 0), mat_idx=2)
    # Pointed crystal tip
    U.add_prism(bm_pivot, sides=6, r_bot=0.36, r_top=0.02, height=0.72, center_bot=(0, -0.34, 2.48), rot_deg=(10, 0, 0), mat_idx=3)
    # Side crystal shard accents
    U.add_prism(bm_pivot, sides=5, r_bot=0.22, r_top=0.02, height=0.95, center_bot=(-0.38, 0.06, 0.88), rot_deg=(6, -18, 0), mat_idx=3)
    U.add_prism(bm_pivot, sides=5, r_bot=0.20, r_top=0.02, height=0.85, center_bot=(0.38, 0.08, 0.88), rot_deg=(6, 18, 0), mat_idx=3)
    U.new_mesh_object("TurntablePivot", bm_pivot, [m_stone, m_bronze, m_crystal, m_amethyst], uv_scale=0.45)

    U.finalize_and_export(HERE, "crystal_reflector_pillar")


if __name__ == "__main__":
    main()
