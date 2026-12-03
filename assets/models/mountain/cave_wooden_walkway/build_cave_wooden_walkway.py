"""
Cave Wooden Walkway (3.2 x 6.0 m span, flat walkable deck top at Z = 0.25 m)
Raised interior mine catwalk bridge spanning subterranean streams or lava fissures.
Exported WITHOUT ground_z shift so deck top stays at local Z = +0.25m while stilt posts extend down to Z = -2.2m.
Sub-object:
  - WalkwayMesh : heavy stringer beams, individual beveled deck planks, stilt posts down to Z=-2.2, low guardrails & bronze bolts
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
    m_plank = U.make_solid_material("ScaffoldPlank", (0.52, 0.36, 0.21, 1.0), roughness=0.84)
    m_bronze = U.make_solid_material("ForgedBronze", (0.60, 0.43, 0.23, 1.0), roughness=0.42, metallic=0.74)

    bm = bmesh.new()

    # Longitudinal under-deck stringers (top at Z = 0.13)
    for sx in (-1.22, 0.0, 1.22):
        U.add_box(bm, (0.28, 6.00, 0.26), (sx, 0.0, 0.00), bevel=0.02, mat_idx=0)

    # Transverse support crossbeams & stilt posts down to Z = -2.20
    for py in (-2.55, 0.0, 2.55):
        U.add_box(bm, (3.10, 0.28, 0.24), (0.0, py, -0.18), bevel=0.02, mat_idx=0)
        for sx in (-1.28, 1.28):
            U.add_box(bm, (0.26, 0.26, 2.15), (sx, py, -1.125), bevel=0.02, mat_idx=0)
        # Diagonal under-truss braces between crossbeam and stilts
        for sign in (-1.0, 1.0):
            U.add_box(bm, (0.16, 0.18, 0.92), (sign * 0.92, py, -0.58), (0.0, sign * 38.0, 0.0), bevel=0.01, mat_idx=0)

    # Individual beveled wooden planks along Y in [-3.0, +3.0], top flush at Z = +0.25
    num_planks = 12
    plank_step = 6.0 / num_planks
    for i in range(num_planks):
        cy = -3.0 + (i + 0.5) * plank_step
        pw = 3.18 if (i % 2 == 0) else 3.12
        U.add_box(bm, (pw, plank_step - 0.04, 0.12), (0.0, cy, 0.19), bevel=0.015, mat_idx=1)

    # Low side guardrails (Z = 0.25 .. 1.05) + bronze corner bolts
    for sx in (-1.52, 1.52):
        # Continuous handrail & mid rail
        U.add_box(bm, (0.14, 5.96, 0.12), (sx, 0.0, 0.98), bevel=0.015, mat_idx=0)
        U.add_box(bm, (0.10, 5.90, 0.08), (sx, 0.0, 0.62), bevel=0.01, mat_idx=1)
        for py in (-2.75, -0.92, 0.92, 2.75):
            U.add_box(bm, (0.18, 0.18, 0.86), (sx, py, 0.66), bevel=0.015, mat_idx=0)
            U.add_box(bm, (0.22, 0.12, 0.10), (sx, py, 0.98), bevel=0.01, mat_idx=2)

    U.new_mesh_object("WalkwayMesh", bm, [m_timber, m_plank, m_bronze], uv_scale=0.35)

    U.finalize_and_export(HERE, "cave_wooden_walkway", ground_z=False)


if __name__ == "__main__":
    main()
