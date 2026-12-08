"""
Cave Rune Brazier Pillar (~1.3 x 1.3 x 3.8 m tall)
Ancient sanctuary octagonal stone column with inlaid cyan rune collars and a flared bronze ember brazier top.
Sub-object:
  - BrazierPillar : stepped DwarvenStone plinth, CooledBasalt & PillarStone shaft, glowing RuneGlow collars, ForgedBronze brazier bowl & HearthEmber coals
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()

    m_plinth = U.make_textured_material("DwarvenStone", "stone_floor_albedo.png", tint=(0.98, 0.96, 0.92, 1.0), roughness=0.82)
    m_shaft = U.make_textured_material("PillarStone", "stone_wall_albedo.png", tint=(0.95, 0.94, 0.90, 1.0), roughness=0.85)
    m_basalt = U.make_textured_material("CooledBasalt", "cooled_basalt_albedo.png", tint=(0.90, 0.92, 1.0, 1.0), roughness=0.86)
    m_rune = U.make_solid_material(
        "RuneGlow",
        (0.32, 0.86, 0.98, 1.0),
        roughness=0.32,
        emission_color=(0.24, 0.84, 1.0, 1.0),
        emission_strength=1.7,
    )
    m_bronze = U.make_solid_material("ForgedBronze", (0.60, 0.43, 0.23, 1.0), roughness=0.42, metallic=0.76)
    m_ember = U.make_solid_material(
        "HearthEmber",
        (1.0, 0.54, 0.12, 1.0),
        roughness=0.30,
        emission_color=(1.0, 0.45, 0.08, 1.0),
        emission_strength=2.2,
    )

    bm = bmesh.new()

    # Stepped octagonal base plinth (Z = 0.0 .. 0.62)
    U.add_prism(bm, sides=8, r_bot=0.70, r_top=0.64, height=0.32, center_bot=(0.0, 0.0, 0.0), bevel=0.02, mat_idx=0)
    U.add_prism(bm, sides=8, r_bot=0.58, r_top=0.50, height=0.30, center_bot=(0.0, 0.0, 0.32), bevel=0.02, mat_idx=2)

    # Lower rune collar (Z = 0.62 .. 0.84)
    U.add_prism(bm, sides=8, r_bot=0.47, r_top=0.47, height=0.22, center_bot=(0.0, 0.0, 0.62), mat_idx=3)

    # Main octagonal fluted column shaft (Z = 0.84 .. 2.74)
    U.add_prism(bm, sides=8, r_bot=0.45, r_top=0.41, height=1.90, center_bot=(0.0, 0.0, 0.84), bevel=0.015, mat_idx=1)
    # 4 vertical stone corner ribs framing the shaft
    for ang_deg in (45.0, 135.0, 225.0, 315.0):
        import math
        rad = math.radians(ang_deg)
        U.add_box(bm, (0.14, 0.14, 1.76), (math.cos(rad) * 0.41, math.sin(rad) * 0.41, 1.79), (0.0, 0.0, ang_deg), bevel=0.01, mat_idx=2)

    # Upper rune collar & stepped stone capital (Z = 2.74 .. 3.28)
    U.add_prism(bm, sides=8, r_bot=0.46, r_top=0.46, height=0.18, center_bot=(0.0, 0.0, 2.74), mat_idx=3)
    U.add_prism(bm, sides=8, r_bot=0.48, r_top=0.62, height=0.36, center_bot=(0.0, 0.0, 2.92), bevel=0.02, mat_idx=0)

    # Flared bronze brazier bowl (Z = 3.28 .. 3.68)
    U.add_prism(bm, sides=8, r_bot=0.38, r_top=0.66, height=0.32, center_bot=(0.0, 0.0, 3.28), bevel=0.015, mat_idx=4)
    U.add_prism(bm, sides=8, r_bot=0.66, r_top=0.68, height=0.10, center_bot=(0.0, 0.0, 3.58), mat_idx=4)

    # Glowing ember coal mound & flame facets at top (Z = 3.55 .. 3.82)
    U.add_faceted_rock(bm, radius_xyz=(0.46, 0.46, 0.18), center=(0.0, 0.0, 3.64), subdiv=1, jitter=0.2, seed=7, flatten_bottom=True, mat_idx=5)
    U.add_prism(bm, sides=5, r_bot=0.16, r_top=0.02, height=0.22, center_bot=(0.0, 0.0, 3.62), mat_idx=5)

    U.new_mesh_object("BrazierPillar", bm, [m_plinth, m_shaft, m_basalt, m_rune, m_bronze, m_ember], uv_scale=0.35)

    U.finalize_and_export(HERE, "cave_rune_brazier_pillar", ground_z=True)


if __name__ == "__main__":
    main()
