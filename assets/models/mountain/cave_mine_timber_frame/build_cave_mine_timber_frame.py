"""
Cave Mine Timber Frame (~5.6 x 1.1 x 4.7 m)
Heavy dwarven mine timber support arch with iron-caged glowing amber lanterns.
Walkable clear opening: X in [-2.05, +2.05], Z in [0.0, 4.05].
Sub-objects:
  - TimberArch : dwarven stone foot plinths, notched heavy timber posts, angled knee braces, top beam & iron brackets
  - Lanterns   : pair of forged-bronze hanging cage lanterns at X = +/-1.85, Z = 3.10 with glowing HearthEmber cores
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()

    m_timber = U.make_solid_material("MiningTimber", (0.36, 0.23, 0.14, 1.0), roughness=0.85)
    m_plank = U.make_solid_material("ScaffoldPlank", (0.49, 0.34, 0.20, 1.0), roughness=0.84)
    m_stone = U.make_textured_material("DwarvenStone", "stone_floor_albedo.png", tint=(0.95, 0.94, 0.90, 1.0), roughness=0.84)
    m_iron = U.make_solid_material("AnvilIron", (0.24, 0.26, 0.30, 1.0), roughness=0.46, metallic=0.78)
    m_bronze = U.make_solid_material("ForgedBronze", (0.60, 0.43, 0.23, 1.0), roughness=0.42, metallic=0.74)
    m_ember = U.make_solid_material(
        "HearthEmber",
        (1.0, 0.56, 0.14, 1.0),
        roughness=0.28,
        emission_color=(1.0, 0.48, 0.10, 1.0),
        emission_strength=2.1,
    )

    # 1. TimberArch
    bm_arch = bmesh.new()
    for sx in (-2.42, 2.42):
        # Stepped stone plinth (Z = 0.0 .. 0.58)
        U.add_box(bm_arch, (0.86, 1.08, 0.34), (sx, 0.0, 0.17), bevel=0.03, mat_idx=2)
        U.add_box(bm_arch, (0.72, 0.94, 0.26), (sx, 0.0, 0.47), bevel=0.03, mat_idx=2)
        # Main vertical timber post (Z = 0.58 .. 4.12)
        U.add_box(bm_arch, (0.54, 0.68, 3.54), (sx, 0.0, 2.35), bevel=0.03, mat_idx=0)
        # Iron reinforcement bands & corner bolts on post
        for bz in (0.95, 2.35, 3.72):
            U.add_box(bm_arch, (0.60, 0.74, 0.16), (sx, 0.0, bz), bevel=0.015, mat_idx=3)
        # Outer wedge buttress & side lagging planks
        sign = -1.0 if sx < 0.0 else 1.0
        U.add_box(bm_arch, (0.34, 0.86, 1.45), (sx + sign * 0.24, 0.0, 1.25), (0.0, sign * -8.0, 0.0), bevel=0.02, mat_idx=1)
        # Diagonal knee brace (stays clear of inner walkway below Z=3.45)
        U.add_box(bm_arch, (0.34, 0.50, 1.32), (sx - sign * 0.48, 0.0, 3.68), (0.0, sign * 42.0, 0.0), bevel=0.02, mat_idx=1)
        # Bracket hook bar holding hanging lantern
        U.add_box(bm_arch, (0.56, 0.14, 0.12), (sx - sign * 0.44, 0.0, 3.44), bevel=0.01, mat_idx=3)

    # Top heavy lintel beam + upper lagging crown (Z = 4.05 .. 4.72)
    U.add_box(bm_arch, (5.60, 0.82, 0.54), (0.0, 0.0, 4.32), bevel=0.04, mat_idx=0)
    U.add_box(bm_arch, (4.40, 1.06, 0.22), (0.0, 0.0, 4.62), bevel=0.02, mat_idx=1)
    # Iron bracket straps binding lintel
    for lx in (-2.05, 0.0, 2.05):
        U.add_box(bm_arch, (0.28, 0.88, 0.60), (lx, 0.0, 4.32), bevel=0.015, mat_idx=3)

    U.new_mesh_object("TimberArch", bm_arch, [m_timber, m_plank, m_stone, m_iron], uv_scale=0.35)

    # 2. Lanterns (hanging at X = +/-1.85, Z = 3.10)
    bm_lant = bmesh.new()
    for sx in (-1.85, 1.85):
        # Chain rod + bronze cap + base pan
        U.add_prism(bm_lant, sides=6, r_bot=0.04, r_top=0.04, height=0.22, center_bot=(sx, 0.0, 3.24), mat_idx=0)
        U.add_prism(bm_lant, sides=6, r_bot=0.22, r_top=0.10, height=0.12, center_bot=(sx, 0.0, 3.18), mat_idx=0)
        U.add_prism(bm_lant, sides=6, r_bot=0.16, r_top=0.18, height=0.08, center_bot=(sx, 0.0, 2.86), mat_idx=0)
        # 4 cage struts around ember core
        for cx, cy in ((-0.13, -0.13), (0.13, -0.13), (-0.13, 0.13), (0.13, 0.13)):
            U.add_box(bm_lant, (0.04, 0.04, 0.28), (sx + cx, cy, 3.06), mat_idx=0)
        # Glowing warm ember crystal core
        U.add_prism(bm_lant, sides=6, r_bot=0.11, r_top=0.11, height=0.24, center_bot=(sx, 0.0, 2.94), mat_idx=1)

    U.new_mesh_object("Lanterns", bm_lant, [m_bronze, m_ember], uv_scale=0.5)

    U.finalize_and_export(HERE, "cave_mine_timber_frame", ground_z=True)


if __name__ == "__main__":
    main()
