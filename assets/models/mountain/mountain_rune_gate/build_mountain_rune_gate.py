"""
6. Mountain Rune Gate (~7.4 x 5.8 x 1.6 m)
Monumental Dwarven double stone sliding gate framed by carved rune arch pillars.
Sub-objects:
  - GateFrame : massive arched stone portal frame & top rune lintel
  - DoorLeft  : left sliding stone door slab
  - DoorRight : right sliding stone door slab
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_wall = U.make_textured_material("GateWall", "stone_wall_albedo.png", tint=(0.84, 0.89, 0.98, 1.0), roughness=0.86)
    m_floor = U.make_textured_material("GateTrim", "stone_floor_albedo.png", tint=(0.86, 0.91, 1.00, 1.0), roughness=0.82)
    m_bronze = U.make_solid_material("GateBronze", color=(0.52, 0.38, 0.24, 1.0), roughness=0.48, metallic=0.68)
    m_rune = U.make_solid_material("GateRune", color=(0.30, 0.85, 0.98, 1.0), roughness=0.35, emission_color=(0.24, 0.82, 1.0, 1.0), emission_strength=1.4)

    # 1. GateFrame (clear inner opening: X in [-2.4, +2.4], Z in [0.15, 4.35])
    bm_frame = bmesh.new()
    # Threshold sill (low walkable curb 0.14m)
    U.add_box(bm_frame, (7.4, 1.56, 0.14), (0, 0, 0.07), bevel=0.02, mat_idx=1)
    # Left & right massive stepped pillars
    for sx in (-3.05, 3.05):
        U.add_box(bm_frame, (1.30, 1.56, 0.65), (sx, 0, 0.325), bevel=0.04, mat_idx=1)
        U.add_box(bm_frame, (1.12, 1.40, 3.85), (sx, 0, 2.55), bevel=0.05, mat_idx=0)
        U.add_box(bm_frame, (1.28, 1.52, 0.42), (sx, 0, 4.55), bevel=0.04, mat_idx=1)
    # Heavy beveled lintel arch beam
    U.add_box(bm_frame, (7.36, 1.52, 0.82), (0, 0, 4.92), bevel=0.06, mat_idx=0)
    U.add_box(bm_frame, (5.40, 1.58, 0.48), (0, 0, 5.48), bevel=0.05, mat_idx=1)
    # Center keystone crest
    U.add_box(bm_frame, (1.05, 1.66, 0.88), (0, 0, 5.36), bevel=0.04, mat_idx=1)
    U.add_box(bm_frame, (0.42, 1.72, 0.42), (0, 0, 5.36), (0, 45, 0), bevel=0.02, mat_idx=3)
    # Flanking rune accents on pillar fronts
    for sx in (-3.05, 3.05):
        U.add_box(bm_frame, (0.36, 1.48, 2.2), (sx, 0, 2.6), bevel=0.01, mat_idx=3)
    U.new_mesh_object("GateFrame", bm_frame, [m_wall, m_floor, m_bronze, m_rune], uv_scale=0.28)

    # 2. DoorLeft & DoorRight (each 2.42m wide so they meet cleanly at X=0)
    for side_name, sign in (("DoorLeft", -1.0), ("DoorRight", 1.0)):
        bm_d = bmesh.new()
        cx = sign * 1.22
        U.add_box(bm_d, (2.40, 0.68, 4.32), (cx, 0, 2.30), bevel=0.04, mat_idx=0)
        # Carved inner frame & bronze cross bands
        U.add_box(bm_d, (1.88, 0.76, 3.72), (cx, 0, 2.30), bevel=0.03, mat_idx=1)
        U.add_box(bm_d, (2.36, 0.82, 0.26), (cx, 0, 1.10), bevel=0.02, mat_idx=2)
        U.add_box(bm_d, (2.36, 0.82, 0.26), (cx, 0, 3.50), bevel=0.02, mat_idx=2)
        # Half-octagon rune medallion near meeting seam
        U.add_box(bm_d, (0.44, 0.86, 0.92), (sign * 0.28, 0, 2.30), bevel=0.02, mat_idx=3)
        U.new_mesh_object(side_name, bm_d, [m_floor, m_wall, m_bronze, m_rune], uv_scale=0.30)

    U.finalize_and_export(HERE, "mountain_rune_gate")


if __name__ == "__main__":
    main()
