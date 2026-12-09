"""
13. Mountain Slate Boulder (~2.6 x 1.8 x 2.2 m)
Natural faceted cool slate-grey rock cluster for terrain borders, paths, and cliffs.
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_rock = U.make_textured_material("SlateRock", "base_rock_albedo.png", tint=(0.82, 0.88, 0.98, 1.0), roughness=0.88)
    m_cliff = U.make_textured_material("SlateAccent", "cliff_rock_albedo.png", tint=(0.76, 0.83, 0.94, 1.0), roughness=0.90)

    bm = bmesh.new()
    U.add_faceted_rock(bm, (1.18, 0.98, 0.96), (-0.12, 0.05, 0.82), subdiv=2, jitter=0.22, seed=101, flatten_bottom=True, mat_idx=0)
    U.add_faceted_rock(bm, (0.76, 0.68, 0.62), (0.72, -0.34, 0.48), subdiv=1, jitter=0.20, seed=102, flatten_bottom=True, mat_idx=1)
    U.add_faceted_rock(bm, (0.58, 0.56, 0.46), (-0.75, 0.48, 0.36), subdiv=1, jitter=0.18, seed=103, flatten_bottom=True, mat_idx=1)

    U.new_mesh_object("MountainSlateBoulder", bm, [m_rock, m_cliff], uv_scale=0.38)
    U.finalize_and_export(HERE, "mountain_slate_boulder")


if __name__ == "__main__":
    main()
