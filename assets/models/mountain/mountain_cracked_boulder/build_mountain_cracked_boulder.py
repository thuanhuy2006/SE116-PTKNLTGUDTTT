"""
1. Mountain Cracked Boulder (~2.8 x 2.5 x 2.6 m)
Faceted cool-slate boulder split by deep dark glowing/amber-orange & charcoal fracture seams
so players immediately recognize it as Hammer-breakable.
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_rock = U.make_textured_material("RockSlab", "base_rock_albedo.png", tint=(0.82, 0.88, 0.96, 1.0), roughness=0.88)
    m_crack = U.make_solid_material("CrackSeam", color=(0.14, 0.12, 0.13, 1.0), roughness=0.95)
    m_glow = U.make_solid_material(
        "CrackEmber",
        color=(0.95, 0.48, 0.12, 1.0),
        roughness=0.45,
        emission_color=(1.0, 0.45, 0.08, 1.0),
        emission_strength=1.4,
    )

    bm = bmesh.new()
    # 4 interlocking rock chunks separated by narrow fracture gaps around a dark core
    U.add_faceted_rock(bm, (0.92, 0.82, 0.88), (-0.42, -0.35, 1.05), subdiv=2, jitter=0.18, seed=11, flatten_bottom=True, mat_idx=0)
    U.add_faceted_rock(bm, (0.95, 0.85, 0.92), (0.44, -0.28, 1.12), subdiv=2, jitter=0.18, seed=22, flatten_bottom=True, mat_idx=0)
    U.add_faceted_rock(bm, (0.88, 0.90, 0.86), (-0.32, 0.42, 0.98), subdiv=2, jitter=0.18, seed=33, flatten_bottom=True, mat_idx=0)
    U.add_faceted_rock(bm, (0.90, 0.86, 0.94), (0.36, 0.40, 1.02), subdiv=2, jitter=0.18, seed=44, flatten_bottom=True, mat_idx=0)
    # Top cap shard
    U.add_faceted_rock(bm, (0.68, 0.62, 0.56), (0.02, 0.04, 1.72), subdiv=1, jitter=0.18, seed=55, flatten_bottom=False, mat_idx=0)
    # Recessed dark fracture core & faint warning ember veins visible inside cracks
    U.add_faceted_rock(bm, (0.72, 0.70, 0.82), (0.0, 0.0, 1.05), subdiv=1, jitter=0.10, seed=66, flatten_bottom=True, mat_idx=1)
    U.add_box(bm, (1.68, 0.12, 1.48), (0.0, 0.02, 1.10), (4, 12, 15), bevel=0.02, mat_idx=2)
    U.add_box(bm, (0.12, 1.62, 1.44), (0.02, 0.0, 1.08), (-8, 5, 8), bevel=0.02, mat_idx=2)

    U.new_mesh_object("CrackedBoulder", bm, [m_rock, m_crack, m_glow], uv_scale=0.4)
    U.finalize_and_export(HERE, "mountain_cracked_boulder")


if __name__ == "__main__":
    main()
