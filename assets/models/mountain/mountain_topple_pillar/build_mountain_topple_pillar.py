"""
3. Mountain Topple Pillar (~1.8 x 7.2 x 1.8 m)
Carved Dwarven stone rune pillar with two sub-objects:
  - CrackedBase : fractured low base pedestal (Hammer target)
  - PillarShaft : 6.2m tall rune-carved column sitting atop CrackedBase (topples sideways/forward across chasm to form bridge!)
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_wall = U.make_textured_material("PillarStone", "stone_wall_albedo.png", tint=(1.0, 1.0, 1.0, 1.0), roughness=0.85)
    m_trim = U.make_textured_material("PillarTrim", "stone_floor_albedo.png", tint=(1.0, 1.0, 1.0, 1.0), roughness=0.80)
    m_ember = U.make_solid_material("FractureGlow", color=(0.98, 0.50, 0.12, 1.0), roughness=0.45, emission_color=(1.0, 0.45, 0.08, 1.0), emission_strength=1.7)
    m_rune = U.make_solid_material("RuneCarving", color=(0.35, 0.78, 0.96, 1.0), roughness=0.4, emission_color=(0.25, 0.75, 1.0, 1.0), emission_strength=1.2)

    # 1. CrackedBase (Z: 0 -> 1.05m)
    bm_base = bmesh.new()
    U.add_box(bm_base, (1.80, 1.80, 0.42), (0.0, 0.0, 0.21), bevel=0.05, mat_idx=1)
    # Weakened cracked neck blocks
    U.add_box(bm_base, (0.64, 0.64, 0.62), (-0.36, -0.34, 0.68), (2, -3, 4), bevel=0.03, mat_idx=0)
    U.add_box(bm_base, (0.62, 0.66, 0.62), (0.36, 0.34, 0.68), (-3, 2, -5), bevel=0.03, mat_idx=0)
    U.add_box(bm_base, (0.58, 0.58, 0.56), (0.32, -0.34, 0.65), (4, 3, -3), bevel=0.03, mat_idx=0)
    U.add_box(bm_base, (0.58, 0.58, 0.56), (-0.34, 0.32, 0.65), (-2, -4, 3), bevel=0.03, mat_idx=0)
    # Glowing crack core at neck (wider so Hammer target reads clearly from top-down)
    U.add_box(bm_base, (1.36, 0.20, 0.48), (0.0, 0.0, 0.68), (0, 0, 18), mat_idx=2)
    U.add_box(bm_base, (0.20, 1.36, 0.48), (0.0, 0.0, 0.68), (0, 0, 18), mat_idx=2)
    U.new_mesh_object("CrackedBase", bm_base, [m_wall, m_trim, m_ember], uv_scale=0.4)

    # 2. PillarShaft (Z: 1.02 -> 7.20m)
    bm_shaft = bmesh.new()
    U.add_box(bm_shaft, (1.46, 1.46, 0.36), (0.0, 0.0, 1.20), bevel=0.04, mat_idx=1)
    U.add_box(bm_shaft, (1.22, 1.22, 5.10), (0.0, 0.0, 3.92), bevel=0.06, mat_idx=0)
    # Decorative rune bands & flat side ribs (help pillar read as walkable bridge when fallen)
    for hz in (2.3, 3.9, 5.5):
        U.add_box(bm_shaft, (1.36, 1.36, 0.24), (0.0, 0.0, hz), bevel=0.03, mat_idx=1)
        U.add_box(bm_shaft, (1.38, 0.34, 0.12), (0.0, 0.0, hz), bevel=0.01, mat_idx=2)
        U.add_box(bm_shaft, (0.34, 1.38, 0.12), (0.0, 0.0, hz), bevel=0.01, mat_idx=2)
    # Capital crown
    U.add_box(bm_shaft, (1.60, 1.60, 0.48), (0.0, 0.0, 6.68), bevel=0.05, mat_idx=1)
    U.add_box(bm_shaft, (1.30, 1.30, 0.28), (0.0, 0.0, 7.06), bevel=0.04, mat_idx=0)
    U.new_mesh_object("PillarShaft", bm_shaft, [m_wall, m_trim, m_rune], uv_scale=0.32)

    U.finalize_and_export(HERE, "mountain_topple_pillar")


if __name__ == "__main__":
    main()
