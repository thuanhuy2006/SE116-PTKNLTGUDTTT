"""
Mountain Minecart Puzzle (~2.2 x 10.0 x 1.4 m)
Dwarven hammer-launched ore ram cart on a 10m rail track with an armored end-dock latch.
Conventions: Blender +Z up, front +Y (Godot -Z), min_z = 0.
Sub-objects:
  - RailTrack : 10.0m wooden sleepers + twin iron rails (centered at 0, 0, 0)
  - CartBody  : placed at (0, -3.5, 0) for clear 4-angle preview; Godot offsets -3.5 on Z inside CartPivot
  - EndDock   : placed at (0, +4.2, 0) for clear 4-angle preview; Godot offsets +4.2 on Z inside EndDock
"""
import math
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()

    m_timber = U.make_solid_material("MiningTimber", (0.36, 0.23, 0.14, 1.0), roughness=0.85)
    m_iron = U.make_solid_material("AnvilIron", (0.24, 0.26, 0.30, 1.0), roughness=0.46, metallic=0.78)
    m_bronze = U.make_solid_material("ForgedBronze", (0.64, 0.45, 0.24, 1.0), roughness=0.40, metallic=0.76)
    m_stone = U.make_textured_material("DwarvenStone", "stone_floor_albedo.png", tint=(0.95, 0.94, 0.90, 1.0), roughness=0.84)
    m_ore = U.make_solid_material(
        "OreChunk",
        (0.35, 0.74, 0.94, 1.0),
        roughness=0.35,
        emission_color=(0.20, 0.68, 0.95, 1.0),
        emission_strength=0.9,
    )
    m_crys = U.make_solid_material(
        "CrystalCyan",
        (0.36, 0.88, 1.0, 1.0),
        roughness=0.18,
        metallic=0.1,
        emission_color=(0.28, 0.84, 1.0, 1.0),
        emission_strength=1.9,
    )
    m_ember = U.make_solid_material(
        "HearthEmber",
        (1.0, 0.56, 0.14, 1.0),
        roughness=0.28,
        emission_color=(1.0, 0.46, 0.08, 1.0),
        emission_strength=2.2,
    )
    m_rune = U.make_solid_material(
        "RuneGlow",
        (0.32, 0.86, 0.98, 1.0),
        roughness=0.30,
        emission_color=(0.24, 0.84, 1.0, 1.0),
        emission_strength=1.6,
    )

    # 1. RailTrack (10.0m along Y in [-5.0, +5.0], gauge 1.15m)
    bm_rail = bmesh.new()
    for i in range(19):
        sy = -4.68 + i * 0.52
        U.add_box(bm_rail, (1.76, 0.18, 0.08), (0.0, sy, 0.04), bevel=0.01, mat_idx=0)
    for rx in (-0.575, 0.575):
        U.add_box(bm_rail, (0.09, 10.0, 0.10), (rx, 0.0, 0.12), bevel=0.01, mat_idx=1)
        for dy in (-4.4, -2.2, 0.0, 2.2, 4.4):
            U.add_box(bm_rail, (0.14, 0.12, 0.06), (rx, dy, 0.09), bevel=0.008, mat_idx=2)
    U.new_mesh_object("RailTrack", bm_rail, [m_timber, m_iron, m_bronze], uv_scale=0.4)

    # 2. CartBody centered around Y = -3.50 (faces +Y with bronze ram prow, -Y with hammer strike plate)
    cy_off = -3.50
    bm_cart = bmesh.new()
    # Axles & 4 flanged iron wheels resting on rail top (z=0.17)
    for wy in (-0.60, 0.60):
        U.add_box(bm_cart, (1.32, 0.11, 0.11), (0.0, cy_off + wy, 0.32), bevel=0.01, mat_idx=1)
        for wx in (-0.575, 0.575):
            U.add_prism(bm_cart, sides=10, r_bot=0.18, r_top=0.18, height=0.09, center_bot=(wx - 0.045, cy_off + wy, 0.32), rot_deg=(0.0, 90.0, 0.0), mat_idx=1)
            U.add_prism(bm_cart, sides=8, r_bot=0.08, r_top=0.08, height=0.14, center_bot=(wx - 0.07, cy_off + wy, 0.32), rot_deg=(0.0, 90.0, 0.0), mat_idx=2)

    # Heavy iron chassis
    U.add_box(bm_cart, (1.28, 1.82, 0.14), (0.0, cy_off, 0.44), bevel=0.015, mat_idx=1)

    # Flared wood-and-iron tub
    U.add_box(bm_cart, (1.38, 1.86, 0.10), (0.0, cy_off, 0.54), bevel=0.02, mat_idx=0)
    for sign in (-1.0, 1.0):
        U.add_box(bm_cart, (0.11, 1.92, 0.66), (sign * 0.70, cy_off, 0.84), (0.0, sign * 10.0, 0.0), bevel=0.015, mat_idx=0)
        U.add_box(bm_cart, (0.15, 1.98, 0.11), (sign * 0.76, cy_off, 1.14), bevel=0.01, mat_idx=1)
        for ry in (-0.60, 0.0, 0.60):
            U.add_box(bm_cart, (0.14, 0.11, 0.64), (sign * 0.72, cy_off + ry, 0.84), (0.0, sign * 10.0, 0.0), bevel=0.01, mat_idx=2)
        U.add_box(bm_cart, (1.38, 0.11, 0.66), (0.0, cy_off + sign * 0.95, 0.84), (sign * -10.0, 0.0, 0.0), bevel=0.015, mat_idx=0)
        U.add_box(bm_cart, (1.50, 0.15, 0.11), (0.0, cy_off + sign * 1.01, 1.14), bevel=0.01, mat_idx=1)

    # Armored bronze ram prow on front (+Y) - symmetric 4-sided wedge pointing +Y
    U.add_box(bm_cart, (1.28, 0.24, 0.44), (0.0, cy_off + 1.08, 0.68), bevel=0.02, mat_idx=1)
    U.add_prism(bm_cart, sides=4, r_bot=0.46, r_top=0.14, height=0.42, center_bot=(0.0, cy_off + 1.16, 0.68), rot_deg=(-90.0, 45.0, 0.0), bevel=0.015, mat_idx=2)

    # Hammer strike anvil plate on back (-Y) with bright glowing ember target core
    U.add_box(bm_cart, (0.86, 0.18, 0.56), (0.0, cy_off - 1.08, 0.78), bevel=0.02, mat_idx=1)
    U.add_box(bm_cart, (0.64, 0.16, 0.40), (0.0, cy_off - 1.15, 0.78), bevel=0.015, mat_idx=2)
    U.add_box(bm_cart, (0.42, 0.12, 0.24), (0.0, cy_off - 1.21, 0.78), bevel=0.01, mat_idx=5)

    # Glowing ore chunks inside tub
    ore_spots = [
        ((0.0, cy_off, 0.98), (0.50, 0.68, 0.24), 11, 3),
        ((-0.24, cy_off - 0.30, 1.02), (0.28, 0.34, 0.22), 12, 3),
        ((0.26, cy_off + 0.28, 1.02), (0.26, 0.32, 0.22), 13, 3),
    ]
    for ctr, rad, sd, m_i in ore_spots:
        U.add_faceted_rock(bm_cart, radius_xyz=rad, center=ctr, subdiv=1, jitter=0.22, seed=sd, flatten_bottom=True, mat_idx=m_i)
    for cx, cy, rz, yaw, tilt, h in (
        (0.05, cy_off + 0.06, 1.06, 20.0, 12.0, 0.36),
        (-0.22, cy_off - 0.15, 1.02, 130.0, 22.0, 0.28),
        (0.24, cy_off + 0.14, 1.02, -70.0, 18.0, 0.26),
    ):
        U.add_prism(bm_cart, sides=5, r_bot=0.11, r_top=0.01, height=h, center_bot=(cx, cy, rz), rot_deg=(tilt, 0.0, yaw), mat_idx=4)

    U.new_mesh_object("CartBody", bm_cart, [m_timber, m_iron, m_bronze, m_ore, m_crys, m_ember], uv_scale=0.45)

    # 3. EndDock centered around Y = +4.20 (stone & bronze bumper dock with rune core)
    dy_off = 4.20
    bm_dock = bmesh.new()
    # Stepped stone anchor plinth straddling end of rail
    U.add_box(bm_dock, (2.20, 1.36, 0.28), (0.0, dy_off, 0.14), bevel=0.03, mat_idx=0)
    U.add_box(bm_dock, (1.88, 1.04, 0.88), (0.0, dy_off + 0.08, 0.72), bevel=0.04, mat_idx=0)
    # Flanking bronze-capped iron buffer posts
    for sx in (-0.82, 0.82):
        U.add_box(bm_dock, (0.38, 1.12, 1.16), (sx, dy_off + 0.04, 0.62), bevel=0.025, mat_idx=1)
        U.add_box(bm_dock, (0.44, 1.18, 0.16), (sx, dy_off + 0.04, 1.24), bevel=0.02, mat_idx=2)
    # Heavy spring-bumper plate facing -Y (receives incoming cart prow)
    U.add_box(bm_dock, (1.18, 0.22, 0.54), (0.0, dy_off - 0.52, 0.68), bevel=0.02, mat_idx=2)
    U.add_box(bm_dock, (0.86, 0.16, 0.34), (0.0, dy_off - 0.60, 0.68), bevel=0.015, mat_idx=1)
    # Top rune crest & beacon crystal
    U.add_box(bm_dock, (0.96, 0.56, 0.22), (0.0, dy_off + 0.08, 1.26), bevel=0.02, mat_idx=2)
    U.add_box(bm_dock, (0.56, 0.32, 0.24), (0.0, dy_off + 0.08, 1.44), bevel=0.015, mat_idx=3)
    U.new_mesh_object("EndDock", bm_dock, [m_stone, m_iron, m_bronze, m_rune], uv_scale=0.35)

    U.finalize_and_export(HERE, "mountain_minecart_puzzle", ground_z=True)


if __name__ == "__main__":
    main()
