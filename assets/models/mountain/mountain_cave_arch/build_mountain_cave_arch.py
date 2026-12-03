"""
Mountain Cave Arch (~7.8 x 3.2 x 6.2 m)
Dwarven ancient carved-stone cave portal arch embedded with natural cliff-rock shoulder buttresses.
Designed with a wide, unobstructed walkable opening (X in [-2.3, +2.3], Z in [0.0, 4.4]).
Sub-objects:
  - ArchMasonry   : massive stepped dwarven stone pillars, trapezoidal arch lintel, keystone & chevron relief
  - RockShoulder  : outer faceted stylized cliff-rock buttresses blending the arch into steep mountain cliffs
  - TorchSconces  : pair of forged-iron cave-mouth wall sconces with glowing warm amber embers
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()

    m_wall = U.make_textured_material(
        "ArchWallStone", "stone_wall_albedo.png", tint=(0.95, 0.93, 0.88, 1.0), roughness=0.84
    )
    m_trim = U.make_textured_material(
        "ArchTrimStone", "stone_floor_albedo.png", tint=(0.98, 0.96, 0.91, 1.0), roughness=0.80
    )
    m_cliff = U.make_textured_material(
        "ArchCliffShoulder", "cliff_rock_albedo.png", tint=(0.98, 0.95, 0.90, 1.0), roughness=0.88
    )
    m_iron = U.make_solid_material(
        "ArchIron", color=(0.22, 0.24, 0.28, 1.0), roughness=0.50, metallic=0.72
    )
    m_bronze = U.make_solid_material(
        "ArchBronze", color=(0.68, 0.49, 0.25, 1.0), roughness=0.42, metallic=0.76
    )
    m_ember = U.make_solid_material(
        "ArchTorchEmber",
        color=(1.0, 0.65, 0.18, 1.0),
        roughness=0.25,
        emission_color=(1.0, 0.56, 0.12, 1.0),
        emission_strength=2.2,
    )

    # 1. ArchMasonry (clear inner doorway: X in [-2.30, +2.30], Z in [0.0, 4.40])
    bm_arch = bmesh.new()
    for sx in (-2.90, 2.90):
        # Heavy base plinth & main carved pillar
        U.add_box(bm_arch, (1.28, 2.50, 0.72), (sx, 0.0, 0.36), bevel=0.05, mat_idx=1)
        U.add_box(bm_arch, (1.14, 2.30, 3.68), (sx, 0.0, 2.56), bevel=0.05, mat_idx=0)
        # Pillar capital block
        U.add_box(bm_arch, (1.32, 2.48, 0.44), (sx, 0.0, 4.58), bevel=0.05, mat_idx=1)
        # Stepped geometric vertical pillar rib relief (front +Y and back -Y)
        for sy in (-1.16, 1.16):
            U.add_box(bm_arch, (0.46, 0.18, 2.85), (sx, sy, 2.52), bevel=0.02, mat_idx=1)

    # Angled upper haunch braces bridging pillar tops into lintel (stays outside X in [-1.85,+1.85] at Z=4.4)
    for sign in (-1.0, 1.0):
        U.add_box(bm_arch, (1.05, 2.34, 0.58), (sign * 2.15, 0.0, 4.48), (0.0, sign * 24.0, 0.0), bevel=0.04, mat_idx=1)

    # Massive main stone arch lintel & stepped top crown (Z = 4.68 .. 6.20)
    U.add_box(bm_arch, (7.05, 2.46, 0.88), (0.0, 0.0, 5.12), bevel=0.06, mat_idx=0)
    U.add_box(bm_arch, (5.40, 2.54, 0.52), (0.0, 0.0, 5.78), bevel=0.05, mat_idx=1)
    # Recessed geometric chevron band on front (+Y) & back (-Y) lintel
    for sign in (-1.0, 1.0):
        U.add_box(bm_arch, (1.85, 0.16, 0.36), (sign * 1.45, 1.24, 5.12), (0.0, sign * -12.0, 0.0), bevel=0.02, mat_idx=1)
        U.add_box(bm_arch, (1.85, 0.16, 0.36), (sign * 1.45, -1.24, 5.12), (0.0, sign * -12.0, 0.0), bevel=0.02, mat_idx=1)

    # Prominent protruding diamond keystone + bronze crest diamond at top center
    U.add_box(bm_arch, (1.20, 2.76, 1.08), (0.0, 0.0, 5.42), bevel=0.05, mat_idx=1)
    U.add_box(bm_arch, (0.64, 2.94, 0.64), (0.0, 0.0, 5.38), (0.0, 45.0, 0.0), bevel=0.03, mat_idx=2)
    U.new_mesh_object("ArchMasonry", bm_arch, [m_wall, m_trim, m_bronze], uv_scale=0.28)

    # 2. RockShoulder (natural cliff-rock shoulders hugging outer flanks so arch blends into mountains)
    bm_rock = bmesh.new()
    shoulders = [
        ((-3.55, 0.10, 1.45), (0.72, 1.55, 1.65), 11),
        ((-3.68, -0.35, 3.35), (0.66, 1.38, 1.40), 17),
        ((3.55, 0.10, 1.45), (0.72, 1.55, 1.65), 23),
        ((3.68, -0.35, 3.35), (0.66, 1.38, 1.40), 29),
        ((-2.90, -0.85, 4.95), (0.85, 1.15, 0.85), 37),
        ((2.90, -0.85, 4.95), (0.85, 1.15, 0.85), 43),
    ]
    for ctr, rad, sd in shoulders:
        U.add_faceted_rock(bm_rock, radius_xyz=rad, center=ctr, subdiv=2, jitter=0.22, seed=sd, flatten_bottom=(ctr[2] < 1.8), mat_idx=0)
    U.new_mesh_object("RockShoulder", bm_rock, [m_cliff], uv_scale=0.24)

    # 3. TorchSconces (front pillar sconces at X = +/-2.55, Y = +1.28, Z = 2.65)
    bm_torch = bmesh.new()
    for sx in (-2.55, 2.55):
        # Bracket arm
        U.add_box(bm_torch, (0.14, 0.34, 0.12), (sx, 1.32, 2.55), bevel=0.01, mat_idx=0)
        # Brazier cup
        U.add_prism(bm_torch, sides=6, r_bot=0.11, r_top=0.19, height=0.24, center_bot=(sx, 1.44, 2.58), bevel=0.01, mat_idx=0)
        # Glowing ember core
        U.add_prism(bm_torch, sides=6, r_bot=0.13, r_top=0.05, height=0.22, center_bot=(sx, 1.44, 2.78), bevel=0.01, mat_idx=1)
    U.new_mesh_object("TorchSconces", bm_torch, [m_iron, m_ember], uv_scale=0.40)

    U.finalize_and_export(HERE, "mountain_cave_arch")


if __name__ == "__main__":
    main()
