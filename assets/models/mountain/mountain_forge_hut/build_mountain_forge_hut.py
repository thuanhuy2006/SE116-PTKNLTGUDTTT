"""
9. Mountain Forge Hut (~7.6 x 5.4 x 6.4 m)
Ancient Dwarven stone forge & miner outpost building for Hub SW:
beveled stone walls, pitched dark slate roof, stone chimney with glowing ember hearth, front timber awning & anvil outside.
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_wall = U.make_textured_material("HutWall", "stone_wall_albedo.png", tint=(1.0, 1.0, 1.0, 1.0), roughness=0.86)
    m_floor = U.make_textured_material("HutBase", "stone_floor_albedo.png", tint=(1.0, 1.0, 1.0, 1.0), roughness=0.82)
    m_roof = U.make_textured_material("SlateRoof", "cooled_basalt_albedo.png", tint=(0.82, 0.88, 0.96, 1.0), roughness=0.82)
    m_wood = U.make_solid_material("ForgeTimber", color=(0.38, 0.25, 0.15, 1.0), roughness=0.85)
    m_iron = U.make_solid_material("AnvilIron", color=(0.24, 0.26, 0.30, 1.0), roughness=0.45, metallic=0.8)
    m_ember = U.make_solid_material("HearthEmber", color=(1.0, 0.45, 0.10, 1.0), roughness=0.4, emission_color=(1.0, 0.42, 0.08, 1.0), emission_strength=2.2)

    bm = bmesh.new()
    # Stone foundation plinth
    U.add_box(bm, (7.2, 5.4, 0.45), (0.0, -0.35, 0.225), bevel=0.04, mat_idx=1)
    # Main stone walls
    U.add_box(bm, (6.4, 4.4, 2.75), (0.0, -0.55, 1.80), bevel=0.06, mat_idx=0)
    # Corner stone buttresses
    for sx in (-3.15, 3.15):
        for sy in (-2.70, 1.60):
            U.add_box(bm, (0.62, 0.62, 2.95), (sx, sy, 1.88), bevel=0.04, mat_idx=1)
    # Pitched dark slate roof (back slopes up toward +Y ridge, front slopes down toward +Y eaves)
    U.add_box(bm, (7.4, 3.10, 0.34), (0.0, -1.78, 3.74), rot_deg=(28, 0, 0), bevel=0.04, mat_idx=2)
    U.add_box(bm, (7.4, 3.10, 0.34), (0.0, 0.68, 3.74), rot_deg=(-28, 0, 0), bevel=0.04, mat_idx=2)
    U.add_box(bm, (7.6, 0.42, 0.42), (0.0, -0.55, 4.38), bevel=0.04, mat_idx=1)
    # Gable stone infill neatly tucked beneath the pitched roof slopes
    U.add_box(bm, (6.0, 2.6, 0.72), (0.0, -0.55, 3.40), bevel=0.04, mat_idx=0)
    U.add_box(bm, (5.8, 1.3, 0.64), (0.0, -0.55, 3.84), bevel=0.04, mat_idx=0)

    # Tall stone chimney on right-back corner with glowing hearth vent
    U.add_box(bm, (1.45, 1.45, 4.85), (2.45, -1.75, 2.85), bevel=0.05, mat_idx=1)
    U.add_box(bm, (1.65, 1.65, 0.32), (2.45, -1.75, 5.26), bevel=0.04, mat_idx=2)
    U.add_box(bm, (0.85, 0.85, 0.16), (2.45, -1.75, 5.42), mat_idx=5)

    # Front Dwarven door & glowing forge window (+Y front)
    U.add_box(bm, (1.55, 0.30, 2.20), (-0.75, 1.66, 1.50), bevel=0.04, mat_idx=1)
    U.add_box(bm, (1.18, 0.24, 1.95), (-0.75, 1.68, 1.42), bevel=0.02, mat_idx=3)
    U.add_box(bm, (1.30, 0.26, 0.95), (1.35, 1.66, 1.85), bevel=0.03, mat_idx=1)
    U.add_box(bm, (0.94, 0.22, 0.62), (1.35, 1.68, 1.85), mat_idx=5)

    # Front timber awning + posts
    U.add_box(bm, (4.8, 1.55, 0.18), (0.0, 2.30, 2.55), rot_deg=(15, 0, 0), bevel=0.02, mat_idx=3)
    U.add_box(bm, (0.24, 0.24, 2.15), (-2.1, 2.82, 1.42), bevel=0.02, mat_idx=3)
    U.add_box(bm, (0.24, 0.24, 2.15), (2.1, 2.82, 1.42), bevel=0.02, mat_idx=3)
    # Front stone patio apron + forge anvil workbench
    U.add_box(bm, (4.8, 1.80, 0.24), (0.0, 2.55, 0.12), bevel=0.03, mat_idx=1)
    U.add_box(bm, (0.72, 0.56, 0.52), (1.35, 2.55, 0.48), bevel=0.03, mat_idx=3)
    U.add_box(bm, (0.88, 0.42, 0.34), (1.35, 2.55, 0.90), bevel=0.03, mat_idx=4)

    U.new_mesh_object("MountainForgeHut", bm, [m_wall, m_floor, m_roof, m_wood, m_iron, m_ember], uv_scale=0.25)
    U.finalize_and_export(HERE, "mountain_forge_hut")


if __name__ == "__main__":
    main()
