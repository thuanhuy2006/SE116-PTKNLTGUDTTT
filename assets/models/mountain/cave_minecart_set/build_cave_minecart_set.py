"""
Cave Minecart Set (~1.5 x 5.0 x 1.2 m)
Dwarven ore minecart loaded with glowing crystal ore chunks on a 5m iron-and-timber rail track.
Sub-objects:
  - RailTrack    : 9 wooden sleepers and parallel 1.15m-gauge iron rails
  - MinecartBody : flanged wheels, iron chassis, flared wood-and-iron cart tub, glowing ore heap & front bumper lantern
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
    m_bronze = U.make_solid_material("ForgedBronze", (0.60, 0.43, 0.23, 1.0), roughness=0.42, metallic=0.74)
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
        emission_color=(1.0, 0.48, 0.10, 1.0),
        emission_strength=2.0,
    )

    # 1. RailTrack (5.0m along Y, gauge 1.15m)
    bm_rail = bmesh.new()
    for i in range(9):
        sy = -2.20 + i * 0.55
        U.add_box(bm_rail, (1.72, 0.18, 0.08), (0.0, sy, 0.04), bevel=0.01, mat_idx=0)
    for rx in (-0.575, 0.575):
        U.add_box(bm_rail, (0.08, 5.00, 0.10), (rx, 0.0, 0.12), bevel=0.01, mat_idx=1)
    U.new_mesh_object("RailTrack", bm_rail, [m_timber, m_iron], uv_scale=0.4)

    # 2. MinecartBody (centered around X=0, Y=0, wheel bottoms at Z=0.16)
    bm_cart = bmesh.new()
    # Axles & 4 flanged iron wheels
    for wy in (-0.54, 0.54):
        U.add_box(bm_cart, (1.28, 0.10, 0.10), (0.0, wy, 0.30), bevel=0.01, mat_idx=1)
        for wx in (-0.575, 0.575):
            U.add_prism(bm_cart, sides=10, r_bot=0.17, r_top=0.17, height=0.08, center_bot=(wx - 0.04, wy, 0.30), rot_deg=(0.0, 90.0, 0.0), mat_idx=1)
            U.add_prism(bm_cart, sides=8, r_bot=0.07, r_top=0.07, height=0.12, center_bot=(wx - 0.06, wy, 0.30), rot_deg=(0.0, 90.0, 0.0), mat_idx=2)

    # Chassis & bottom floor
    U.add_box(bm_cart, (1.24, 1.62, 0.12), (0.0, 0.0, 0.41), bevel=0.015, mat_idx=1)

    # Flared wooden tub panels + iron trim bands (height Z = 0.45 .. 1.08)
    U.add_box(bm_cart, (1.36, 1.72, 0.10), (0.0, 0.0, 0.50), bevel=0.02, mat_idx=0)
    for sign in (-1.0, 1.0):
        # Side flared walls
        U.add_box(bm_cart, (0.10, 1.78, 0.62), (sign * 0.68, 0.0, 0.78), (0.0, sign * 11.0, 0.0), bevel=0.015, mat_idx=0)
        U.add_box(bm_cart, (0.14, 1.84, 0.10), (sign * 0.74, 0.0, 1.06), bevel=0.01, mat_idx=1)
        # Vertical iron rib bands
        for ry in (-0.55, 0.0, 0.55):
            U.add_box(bm_cart, (0.13, 0.10, 0.60), (sign * 0.70, ry, 0.78), (0.0, sign * 11.0, 0.0), bevel=0.01, mat_idx=1)
        # Front & back flared end walls
        U.add_box(bm_cart, (1.36, 0.10, 0.62), (0.0, sign * 0.88, 0.78), (sign * -10.0, 0.0, 0.0), bevel=0.015, mat_idx=0)
        U.add_box(bm_cart, (1.48, 0.14, 0.10), (0.0, sign * 0.94, 1.06), bevel=0.01, mat_idx=1)

    # Front bumper lantern (+Y face)
    U.add_box(bm_cart, (0.24, 0.14, 0.24), (0.0, 0.99, 0.78), bevel=0.015, mat_idx=2)
    U.add_box(bm_cart, (0.14, 0.16, 0.14), (0.0, 1.01, 0.78), mat_idx=5)

    # Glowing faceted crystal ore heap inside cart
    ore_spots = [
        ((0.0, 0.0, 0.94), (0.52, 0.68, 0.24), 1, 3),
        ((-0.26, -0.32, 0.98), (0.28, 0.34, 0.24), 2, 3),
        ((0.28, 0.28, 0.98), (0.26, 0.32, 0.22), 3, 3),
        ((-0.22, 0.36, 1.00), (0.24, 0.24, 0.20), 4, 3),
    ]
    for ctr, rad, sd, m_i in ore_spots:
        U.add_faceted_rock(bm_cart, radius_xyz=rad, center=ctr, subdiv=1, jitter=0.22, seed=sd, flatten_bottom=True, mat_idx=m_i)

    # Protruding faceted crystal shards on top
    for cx, cy, rz, yaw, tilt, h in (
        (0.05, 0.05, 1.02, 20.0, 12.0, 0.36),
        (-0.22, -0.15, 0.98, 130.0, 22.0, 0.28),
        (0.24, 0.12, 0.98, -70.0, 18.0, 0.26),
    ):
        U.add_prism(bm_cart, sides=5, r_bot=0.11, r_top=0.01, height=h, center_bot=(cx, cy, rz), rot_deg=(tilt, 0.0, yaw), mat_idx=4)

    U.new_mesh_object("MinecartBody", bm_cart, [m_timber, m_iron, m_bronze, m_ore, m_crys, m_ember], uv_scale=0.45)

    U.finalize_and_export(HERE, "cave_minecart_set", ground_z=True)


if __name__ == "__main__":
    main()
