"""
5. Crystal Receiver Pedestal (~1.8 x 2.1 x 1.8 m)
Ancient carved Dwarven rune altar with recessed glowing cyan crystal core socket.
Sub-objects:
  - AltarBody  : carved stone plinth + side rune slabs
  - CoreCrystal: glowing cyan receiver gem that lights up bright when beam hits
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_stone = U.make_textured_material("AltarStone", "stone_floor_albedo.png", tint=(0.86, 0.90, 0.98, 1.0), roughness=0.82)
    m_wall = U.make_textured_material("AltarTrim", "stone_wall_albedo.png", tint=(0.80, 0.86, 0.95, 1.0), roughness=0.85)
    m_rune = U.make_solid_material("RuneGlow", color=(0.24, 0.88, 0.96, 1.0), roughness=0.35, emission_color=(0.18, 0.88, 1.0, 1.0), emission_strength=1.5)
    m_core = U.make_solid_material("ReceiverCore", color=(0.45, 0.95, 1.0, 1.0), roughness=0.15, emission_color=(0.35, 0.95, 1.0, 1.0), emission_strength=2.2)

    bm_altar = bmesh.new()
    # Stepped square base
    U.add_box(bm_altar, (1.80, 1.80, 0.28), (0, 0, 0.14), bevel=0.04, mat_idx=0)
    U.add_box(bm_altar, (1.42, 1.42, 0.24), (0, 0, 0.40), bevel=0.03, mat_idx=0)
    # Central pedestal shaft
    U.add_box(bm_altar, (1.02, 1.02, 0.98), (0, 0, 1.01), bevel=0.05, mat_idx=1)
    # 4 corner buttress ribs
    for sx in (-0.48, 0.48):
        for sy in (-0.48, 0.48):
            U.add_box(bm_altar, (0.24, 0.24, 1.12), (sx, sy, 1.04), bevel=0.03, mat_idx=0)
    # Glowing rune plates on all 4 sides
    U.add_box(bm_altar, (0.42, 1.08, 0.46), (0, 0, 1.04), bevel=0.01, mat_idx=2)
    U.add_box(bm_altar, (1.08, 0.42, 0.46), (0, 0, 1.04), bevel=0.01, mat_idx=2)
    # Top basin rim
    U.add_box(bm_altar, (1.32, 1.32, 0.22), (0, 0, 1.60), bevel=0.04, mat_idx=0)
    U.new_mesh_object("AltarBody", bm_altar, [m_stone, m_wall, m_rune], uv_scale=0.45)

    # Top glowing crystal receiver core
    bm_core = bmesh.new()
    U.add_prism(bm_core, sides=6, r_bot=0.28, r_top=0.34, height=0.26, center_bot=(0, 0, 1.66), mat_idx=0)
    U.add_prism(bm_core, sides=6, r_bot=0.34, r_top=0.02, height=0.26, center_bot=(0, 0, 1.92), mat_idx=0)
    U.new_mesh_object("CoreCrystal", bm_core, [m_core], uv_scale=0.5)

    U.finalize_and_export(HERE, "crystal_receiver_pedestal")


if __name__ == "__main__":
    main()
