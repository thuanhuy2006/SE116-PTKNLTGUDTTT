"""
8. Basalt Column Cluster (~3.8 x 5.2 x 3.4 m)
Stepped cluster of 9 tall hexagonal dark charcoal basalt columns for lining lava rivers and cliffs.
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_basalt = U.make_textured_material("BasaltPillar", "cooled_basalt_albedo.png", tint=(0.94, 0.96, 1.02, 1.0), roughness=0.86)
    m_cliff = U.make_textured_material("BasaltCap", "cliff_rock_albedo.png", tint=(0.45, 0.48, 0.54, 1.0), roughness=0.88)

    bm = bmesh.new()
    cols = [
        (-0.20, -0.15, 0.72, 5.20, 0),
        (-1.05, -0.35, 0.64, 4.30, 1),
        (0.72, -0.40, 0.66, 4.05, 0),
        (-0.55, 0.72, 0.62, 3.65, 1),
        (0.58, 0.66, 0.58, 3.10, 0),
        (-1.45, 0.48, 0.52, 2.75, 0),
        (1.38, 0.18, 0.54, 2.60, 1),
        (0.08, -1.08, 0.56, 2.95, 0),
        (-0.98, -1.12, 0.46, 2.20, 1),
    ]
    for px, py, rad, h, mi in cols:
        U.add_prism(bm, sides=6, r_bot=rad * 1.06, r_top=rad * 0.96, height=h, center_bot=(px, py, 0.0), bevel=0.03, mat_idx=mi)
    U.new_mesh_object("BasaltColumnCluster", bm, [m_basalt, m_cliff], uv_scale=0.35)
    U.finalize_and_export(HERE, "basalt_column_cluster")


if __name__ == "__main__":
    main()
