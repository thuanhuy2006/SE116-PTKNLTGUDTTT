"""
Mountain Forge Lift (~4.1 x 4.1 x 3.2 m)
Dwarven stone-and-iron geared lift platform with twin bronze drive gears on the North frame
(leaves South/East/West sides open and never occludes the South-looking top-down camera).
Conventions: Blender +Z up, front +Y (Godot -Z), min_z = 0.
Sub-objects:
  - BaseFrame    : low perimeter stone rim + 2 North rack columns & crossbar
  - PlatformDeck : 3.3 x 3.3 x 0.42m Dwarven stone deck with iron rim & rune border
  - GearLeft     : 10-tooth bronze drive gear at (-1.65, +1.55, 1.45)
  - GearRight    : 10-tooth bronze drive gear at (+1.65, +1.55, 1.45)
"""
import math
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def _build_gear_bmesh(bm: bmesh.types.BMesh, cx: float, cy: float, cz: float) -> None:
    # Outer rim & central axle hub rotating around X axis
    U.add_prism(
        bm,
        sides=12,
        r_bot=0.46,
        r_top=0.46,
        height=0.20,
        center_bot=(cx - 0.10, cy, cz),
        rot_deg=(0.0, 90.0, 0.0),
        bevel=0.012,
        mat_idx=0,
    )
    U.add_prism(
        bm,
        sides=8,
        r_bot=0.22,
        r_top=0.22,
        height=0.30,
        center_bot=(cx - 0.15, cy, cz),
        rot_deg=(0.0, 90.0, 0.0),
        bevel=0.01,
        mat_idx=1,
    )
    # 10 gear teeth radially in Y-Z plane
    for ti in range(10):
        ang = math.radians(ti * 36.0)
        ty = cy + math.cos(ang) * 0.49
        tz = cz + math.sin(ang) * 0.49
        U.add_box(
            bm,
            (0.18, 0.13, 0.13),
            (cx, ty, tz),
            (math.degrees(ang), 0.0, 0.0),
            bevel=0.01,
            mat_idx=0,
        )


def main():
    U.reset_scene()

    m_stone = U.make_textured_material("DwarvenStone", "stone_floor_albedo.png", tint=(0.94, 0.94, 0.92, 1.0), roughness=0.84)
    m_wall = U.make_textured_material("StoneWall", "stone_wall_albedo.png", tint=(0.86, 0.88, 0.94, 1.0), roughness=0.86)
    m_basalt = U.make_textured_material("CooledBasalt", "cooled_basalt_albedo.png", tint=(0.88, 0.90, 0.96, 1.0), roughness=0.86)
    m_iron = U.make_solid_material("AnvilIron", (0.24, 0.26, 0.30, 1.0), roughness=0.45, metallic=0.80)
    m_bronze = U.make_solid_material("ForgedBronze", (0.64, 0.45, 0.23, 1.0), roughness=0.38, metallic=0.78)
    m_rune = U.make_solid_material(
        "RuneGlow",
        (0.32, 0.86, 0.98, 1.0),
        roughness=0.28,
        emission_color=(0.24, 0.84, 1.0, 1.0),
        emission_strength=1.7,
    )
    m_ember = U.make_solid_material(
        "HearthEmber",
        (1.0, 0.56, 0.14, 1.0),
        roughness=0.30,
        emission_color=(1.0, 0.46, 0.08, 1.0),
        emission_strength=2.0,
    )

    # 1. BaseFrame: low curb on S/E/W + 2 sturdy rack columns on North (+Y)
    bm_base = bmesh.new()
    # Recessed floor pit baseplate
    U.add_box(bm_base, (3.92, 3.92, 0.10), (0.0, 0.0, 0.05), bevel=0.015, mat_idx=2)
    # Low walkable bevelled threshold curbs on South, West, East (<= 0.16m high)
    U.add_box(bm_base, (4.06, 0.34, 0.16), (0.0, -1.89, 0.08), bevel=0.02, mat_idx=0)
    U.add_box(bm_base, (0.34, 3.72, 0.16), (-1.89, -0.02, 0.08), bevel=0.02, mat_idx=0)
    U.add_box(bm_base, (0.34, 3.72, 0.16), (1.89, -0.02, 0.08), bevel=0.02, mat_idx=0)
    # North heavy stone sill
    U.add_box(bm_base, (4.12, 0.56, 0.26), (0.0, 1.80, 0.13), bevel=0.025, mat_idx=1)

    # Twin North rack columns (x = +/-1.65, y = +1.82, z = 0.20 .. 3.05)
    for sx in (-1.65, 1.65):
        U.add_box(bm_base, (0.64, 0.58, 0.48), (sx, 1.82, 0.44), bevel=0.03, mat_idx=0)
        U.add_box(bm_base, (0.48, 0.46, 2.30), (sx, 1.82, 1.82), bevel=0.03, mat_idx=1)
        U.add_box(bm_base, (0.58, 0.56, 0.24), (sx, 1.82, 3.05), bevel=0.02, mat_idx=4)
        # Iron vertical rack rail facing South (flush at y = 1.54)
        U.add_box(bm_base, (0.18, 0.12, 2.50), (sx, 1.54, 1.60), bevel=0.01, mat_idx=3)
        # Small top ember lantern cap
        U.add_box(bm_base, (0.28, 0.28, 0.16), (sx, 1.82, 3.22), bevel=0.015, mat_idx=6)

    # North top tie beam connecting both columns (z = 2.86)
    U.add_box(bm_base, (3.00, 0.36, 0.32), (0.0, 1.82, 2.86), bevel=0.025, mat_idx=3)
    U.add_box(bm_base, (1.10, 0.42, 0.26), (0.0, 1.82, 2.86), bevel=0.02, mat_idx=5)

    U.new_mesh_object("BaseFrame", bm_base, [m_stone, m_wall, m_basalt, m_iron, m_bronze, m_rune, m_ember], uv_scale=0.35)

    # 2. PlatformDeck (3.30 x 3.30 x 0.42m, clean stone floor + thin glowing rune trim + stepped crest)
    bm_deck = bmesh.new()
    U.add_box(bm_deck, (3.24, 3.24, 0.38), (0.0, 0.0, 0.19), bevel=0.03, mat_idx=0)
    U.add_box(bm_deck, (3.34, 3.34, 0.14), (0.0, 0.0, 0.24), bevel=0.015, mat_idx=1)
    # 4 thin glowing rune inlay strips along the stone deck border (top at z = 0.395, zero Z-fighting)
    for sy in (-1.18, 1.18):
        U.add_box(bm_deck, (2.48, 0.12, 0.03), (0.0, sy, 0.385), bevel=0.008, mat_idx=3)
    for sx in (-1.18, 1.18):
        U.add_box(bm_deck, (0.12, 2.24, 0.03), (sx, 0.0, 0.385), bevel=0.008, mat_idx=3)
    # Stepped center bronze forge crest + rune core
    U.add_prism(bm_deck, sides=8, r_bot=0.62, r_top=0.56, height=0.04, center_bot=(0.0, 0.0, 0.38), rot_deg=(0.0, 0.0, 22.5), bevel=0.008, mat_idx=2)
    U.add_prism(bm_deck, sides=8, r_bot=0.32, r_top=0.28, height=0.03, center_bot=(0.0, 0.0, 0.42), rot_deg=(0.0, 0.0, 22.5), bevel=0.006, mat_idx=3)
    U.new_mesh_object("PlatformDeck", bm_deck, [m_stone, m_iron, m_bronze, m_rune], uv_scale=0.35)

    # 3. Twin Bronze Drive Gears on the North frame (x = +/-1.65, y = +1.42, z = 1.45)
    bm_gl = bmesh.new()
    _build_gear_bmesh(bm_gl, -1.65, 1.42, 1.45)
    U.new_mesh_object("GearLeft", bm_gl, [m_bronze, m_iron], uv_scale=0.45)

    bm_gr = bmesh.new()
    _build_gear_bmesh(bm_gr, 1.65, 1.42, 1.45)
    U.new_mesh_object("GearRight", bm_gr, [m_bronze, m_iron], uv_scale=0.45)

    U.finalize_and_export(HERE, "mountain_forge_lift", ground_z=True)


if __name__ == "__main__":
    main()
