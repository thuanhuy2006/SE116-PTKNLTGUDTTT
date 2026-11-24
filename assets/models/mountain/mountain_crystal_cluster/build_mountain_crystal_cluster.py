"""
11. Mountain Crystal Cluster (~1.9 x 2.2 x 1.7 m)
Cluster of 5 faceted glowing amethyst-purple and cyan crystals jutting from a dark basalt rock base.
Exclusively placed inside/at the mouth of the Crystal Cave.
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_basalt = U.make_textured_material("CrystalBaseRock", "cooled_basalt_albedo.png", tint=(0.86, 0.90, 1.0, 1.0), roughness=0.88)
    m_cyan = U.make_solid_material("CrystalCyan", color=(0.30, 0.86, 1.0, 1.0), roughness=0.18, emission_color=(0.25, 0.82, 1.0, 1.0), emission_strength=1.8)
    m_purple = U.make_solid_material("CrystalAmethyst", color=(0.72, 0.34, 0.98, 1.0), roughness=0.20, emission_color=(0.68, 0.28, 0.98, 1.0), emission_strength=1.7)

    bm = bmesh.new()
    # Dark basalt bed
    U.add_faceted_rock(bm, (0.95, 0.85, 0.45), (0.0, 0.0, 0.28), subdiv=1, jitter=0.18, seed=88, flatten_bottom=True, mat_idx=0)
    # 5 angled crystal spires (tall body + pointed cap)
    spires = [
        ((0.0, 0.0, 0.35), (0.28, 1.45, 0.48), (6, -8, 10), 2),
        ((-0.42, 0.18, 0.32), (0.22, 1.10, 0.38), (12, -26, 20), 1),
        ((0.44, -0.14, 0.32), (0.21, 1.00, 0.36), (-14, 24, -15), 1),
        ((-0.18, -0.44, 0.28), (0.18, 0.78, 0.30), (-24, -12, 5), 2),
        ((0.26, 0.42, 0.28), (0.17, 0.72, 0.28), (22, 14, 0), 2),
    ]
    for pos, (rad, h, tip_h), rot, mi in spires:
        U.add_prism(bm, sides=6, r_bot=rad, r_top=rad * 0.82, height=h, center_bot=pos, rot_deg=rot, mat_idx=mi)
        # Compute tip base roughly along rotated Z
        import math
        from mathutils import Euler, Vector
        v_up = Euler((math.radians(rot[0]), math.radians(rot[1]), math.radians(rot[2])), "XYZ").to_matrix() @ Vector((0, 0, h))
        tip_pos = (pos[0] + v_up.x, pos[1] + v_up.y, pos[2] + v_up.z)
        U.add_prism(bm, sides=6, r_bot=rad * 0.82, r_top=0.015, height=tip_h, center_bot=tip_pos, rot_deg=rot, mat_idx=mi)

    U.new_mesh_object("MountainCrystalCluster", bm, [m_basalt, m_cyan, m_purple], uv_scale=0.5)
    U.finalize_and_export(HERE, "mountain_crystal_cluster")


if __name__ == "__main__":
    main()
