"""
12. Mountain Mining Scaffold (~5.2 x 4.4 x 3.2 m)
Sturdy quarry timber scaffold platform with cross-braces, access ladder, and ore crates.
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_wood = U.make_solid_material("ScaffoldWood", color=(0.40, 0.27, 0.16, 1.0), roughness=0.86)
    m_plank = U.make_solid_material("ScaffoldPlank", color=(0.50, 0.35, 0.21, 1.0), roughness=0.84)
    m_iron = U.make_solid_material("IronBracket", color=(0.24, 0.26, 0.30, 1.0), roughness=0.5, metallic=0.75)
    m_ore = U.make_solid_material("OreChunk", color=(0.35, 0.72, 0.92, 1.0), roughness=0.35, emission_color=(0.2, 0.65, 0.95, 1.0), emission_strength=0.6)

    bm = bmesh.new()
    # 4 main corner posts + 2 mid posts
    for px in (-2.2, 0.0, 2.2):
        for py in (-1.2, 1.2):
            U.add_box(bm, (0.24, 0.24, 3.05), (px, py, 1.525), bevel=0.02, mat_idx=0)
    # Deck stringers & planks at z=2.25m
    U.add_box(bm, (4.85, 0.22, 0.22), (0, -1.2, 2.22), bevel=0.02, mat_idx=0)
    U.add_box(bm, (4.85, 0.22, 0.22), (0, 1.2, 2.22), bevel=0.02, mat_idx=0)
    for i in range(9):
        px = -2.2 + i * 0.55
        U.add_box(bm, (0.48, 2.75, 0.12), (px, 0.0, 2.38), bevel=0.015, mat_idx=1)
    # Cross-braces along back & sides
    U.add_box(bm, (2.6, 0.14, 0.14), (-1.1, -1.2, 1.2), (0, 36, 0), mat_idx=0)
    U.add_box(bm, (2.6, 0.14, 0.14), (1.1, -1.2, 1.2), (0, -36, 0), mat_idx=0)
    # Back safety railing
    U.add_box(bm, (4.65, 0.16, 0.16), (0, -1.2, 3.00), bevel=0.02, mat_idx=0)
    # Front access ladder (+Y)
    U.add_box(bm, (0.12, 0.14, 2.65), (-1.35, 1.52, 1.28), (12, 0, 0), mat_idx=0)
    U.add_box(bm, (0.12, 0.14, 2.65), (-0.65, 1.52, 1.28), (12, 0, 0), mat_idx=0)
    for r in range(6):
        rz = 0.35 + r * 0.38
        ry = 1.72 - r * 0.08
        U.add_box(bm, (0.72, 0.10, 0.10), (-1.0, ry, rz), mat_idx=1)
    # Ore crate on deck & crate below
    U.add_box(bm, (0.95, 0.95, 0.72), (1.25, 0.15, 2.80), (0, 0, 14), bevel=0.03, mat_idx=1)
    U.add_box(bm, (0.98, 0.98, 0.12), (1.25, 0.15, 2.60), (0, 0, 14), mat_idx=2)
    U.add_faceted_rock(bm, (0.28, 0.25, 0.24), (1.25, 0.15, 3.16), subdiv=1, jitter=0.18, seed=9, mat_idx=3)
    U.add_box(bm, (1.10, 0.90, 0.78), (0.95, 0.0, 0.39), (0, 0, -18), bevel=0.03, mat_idx=1)

    U.new_mesh_object("MountainMiningScaffold", bm, [m_wood, m_plank, m_iron, m_ore], uv_scale=0.4)
    U.finalize_and_export(HERE, "mountain_mining_scaffold")


if __name__ == "__main__":
    main()
