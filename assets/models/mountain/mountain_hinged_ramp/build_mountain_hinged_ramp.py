"""
2. Mountain Hinged Ramp (~4.4 x 1.6 x 6.8 m)
Dwarven stone-and-timber hinged bridge/ramp with separate sub-objects:
  - HingeBase   : anchored stone pier + bronze/iron hinge axle at Y = -3.1 (Godot +Z pivot end)
  - RampDeck    : walkable stone-slab & timber-framed ramp deck (starts resting horizontally from Y = -3.1 to +3.3, ready to pivot cleanly around HingeBase!)
  - CrackedWedge: removable cracked stone wedge prop under the far end (+Y) that the Hammer shatters
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_stone = U.make_textured_material("DwarvenStone", "stone_floor_albedo.png", tint=(1.0, 1.0, 1.0, 1.0), roughness=0.84)
    m_wood = U.make_solid_material("MiningTimber", color=(0.38, 0.25, 0.15, 1.0), roughness=0.86)
    m_bronze = U.make_solid_material("ForgedBronze", color=(0.60, 0.42, 0.24, 1.0), roughness=0.45, metallic=0.72)
    m_wedge_rock = U.make_textured_material("WedgeRock", "base_rock_albedo.png", tint=(0.92, 0.96, 1.00, 1.0), roughness=0.88)
    m_ember = U.make_solid_material("WedgeCrack", color=(0.98, 0.48, 0.12, 1.0), roughness=0.5, emission_color=(1.0, 0.42, 0.08, 1.0), emission_strength=1.4)

    # 1. HingeBase (anchored pivot pier at Y = -2.9)
    bm_base = bmesh.new()
    U.add_box(bm_base, (4.2, 1.1, 0.52), (0.0, -2.9, 0.26), bevel=0.05, mat_idx=0)
    U.add_box(bm_base, (0.55, 0.72, 1.05), (-1.75, -2.9, 0.525), bevel=0.04, mat_idx=0)
    U.add_box(bm_base, (0.55, 0.72, 1.05), (1.75, -2.9, 0.525), bevel=0.04, mat_idx=0)
    # Bronze hinge axle & brackets (centered symmetrically from X=-2.05 to X=+2.05)
    U.add_prism(bm_base, sides=10, r_bot=0.14, r_top=0.14, height=4.1, center_bot=(-2.05, -2.9, 0.82), rot_deg=(0, 90, 0), mat_idx=2)
    U.add_box(bm_base, (0.34, 0.46, 0.44), (-1.35, -2.9, 0.82), bevel=0.03, mat_idx=2)
    U.add_box(bm_base, (0.34, 0.46, 0.44), (1.35, -2.9, 0.82), bevel=0.03, mat_idx=2)
    U.new_mesh_object("HingeBase", bm_base, [m_stone, m_wood, m_bronze], uv_scale=0.35)

    # 2. RampDeck (raised/supported slightly above Z=0, hinged at Y=-2.9; spans Y in [-3.0, +3.4])
    bm_deck = bmesh.new()
    # Heavy side timber stringers
    U.add_box(bm_deck, (0.32, 6.2, 0.38), (-1.58, 0.25, 0.82), bevel=0.03, mat_idx=1)
    U.add_box(bm_deck, (0.32, 6.2, 0.38), (1.58, 0.25, 0.82), bevel=0.03, mat_idx=1)
    # Cross beams underneath
    for py in (-2.4, -1.1, 0.2, 1.5, 2.8):
        U.add_box(bm_deck, (3.3, 0.28, 0.26), (0.0, py, 0.70), bevel=0.02, mat_idx=1)
    # Walkable beveled stone slabs across deck
    for i in range(6):
        py = -2.35 + i * 1.04
        U.add_box(bm_deck, (2.82, 0.96, 0.22), (0.0, py, 0.95), bevel=0.03, mat_idx=0)
    # Low stone side curbs (keep walking edge readable without blocking camera)
    U.add_box(bm_deck, (0.28, 6.1, 0.36), (-1.58, 0.25, 1.12), bevel=0.03, mat_idx=0)
    U.add_box(bm_deck, (0.28, 6.1, 0.36), (1.58, 0.25, 1.12), bevel=0.03, mat_idx=0)
    # Metal corner strap plates
    for sx in (-1.58, 1.58):
        for py in (-2.5, 0.25, 3.0):
            U.add_box(bm_deck, (0.36, 0.24, 0.44), (sx, py, 0.92), bevel=0.02, mat_idx=2)
    U.new_mesh_object("RampDeck", bm_deck, [m_stone, m_wood, m_bronze], uv_scale=0.35)

    # 3. CrackedWedge (support wedge under front end Y=+2.55 that Foxy smashes with Hammer)
    bm_wedge = bmesh.new()
    U.add_faceted_rock(bm_wedge, (0.95, 0.65, 0.44), (-0.42, 2.55, 0.34), subdiv=1, jitter=0.16, seed=71, flatten_bottom=True, mat_idx=0)
    U.add_faceted_rock(bm_wedge, (0.92, 0.62, 0.44), (0.44, 2.55, 0.34), subdiv=1, jitter=0.16, seed=72, flatten_bottom=True, mat_idx=0)
    U.add_box(bm_wedge, (0.14, 1.10, 0.56), (0.0, 2.55, 0.36), (0, 8, 5), bevel=0.01, mat_idx=1)
    U.new_mesh_object("CrackedWedge", bm_wedge, [m_wedge_rock, m_ember], uv_scale=0.45)

    U.finalize_and_export(HERE, "mountain_hinged_ramp")


if __name__ == "__main__":
    main()
