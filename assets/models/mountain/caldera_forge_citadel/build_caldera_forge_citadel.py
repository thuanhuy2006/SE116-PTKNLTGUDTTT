"""
10. Colossal Blackrock-Style Ziggurat Caldera Forge Citadel (~63.5 x 31.0 x 46.5 m above deck, -14 m foundation piers)
Monumental Northeast volcano fortress (Method B - Stepped Iron Ziggurat Foundry & Brazier Crown):
  - Central 3-tier iron/basalt ziggurat foundry with upward-curved anvil-horn eaves, diagonal buttresses,
    bronze zig-zag trims, 2 glowing recessed furnace-maw bays beside the central gate opening, heavy curved exhaust pipes,
    4 Tier-3 flame brazier turrets, and crowning 12-sided blast-furnace drum with a spoked gear boiler porthole.
  - West Wing Vaulted Archway (centered X=+23.0 -> world X=166.0) straddling SongDungNham_KheLoRen / ThacDungNham_NuiLua2.
  - East Wing Slag-Spout Foundry (centered X=-23.0 -> world X=212.0, trough at (X=-23.0, Y=+17.0, Z=19.0) -> world (212, 48, -44))
    feeding ThacDungNham_NuiLua1 straight out of a bronze-rimmed cantilevered magma trough.
  - Front faces +Y (Godot -Z). Placed at CITADEL_POS = (189.0, 29.0, -61.0), rot_y = 180 deg.
"""
import math
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U

# Central gate opening in the Tier 1 front wall + forecourt (collision in tools/build_mountain_object_scenes.gd matches)
GATE_HALF_W = 3.8
GATE_TOP = 10.6
STAIR_FRONT = 15.0
STAIR_TREAD = 0.5
STAIR_RISE = 0.3
CAULDRON_X = 10.4
CAULDRON_Y = 11.9


def _add_anvil_horn_eaves(bm, cx: float, cy: float, z_eave: float, width: float, depth: float, thick: float, flare: float, mat_iron: int = 0, mat_bronze: int = 3) -> None:
    """Flared iron foundry roof eaves with dramatic upward-angled anvil horns on left/right sides."""
    # Main overhanging iron roof slab
    U.add_box(bm, (width + flare * 1.4, depth + flare * 1.6, thick), (cx, cy, z_eave), bevel=0.10, mat_idx=mat_iron)
    # Bronze fascia trim under the front/back lip
    U.add_box(bm, (width + flare * 1.1, depth + flare * 1.3, thick * 0.42), (cx, cy, z_eave - thick * 0.55), bevel=0.04, mat_idx=mat_bronze)
    # Left & Right sweeping upward anvil horns
    horn_len = flare * 2.2
    for side in (-1.0, 1.0):
        hx = cx + side * (width * 0.5 + flare * 1.05)
        rot_y = -side * 22.0
        U.add_box(bm, (horn_len, depth + flare * 1.45, thick * 0.86), (hx, cy, z_eave + thick * 0.48), rot_deg=(0.0, rot_y, 0.0), bevel=0.08, mat_idx=mat_iron)
        # Bronze horn tip cap
        tx = hx + side * (horn_len * 0.46)
        tz = z_eave + thick * 0.48 + math.sin(math.radians(22.0)) * (horn_len * 0.46)
        U.add_box(bm, (horn_len * 0.28, depth + flare * 1.15, thick * 0.72), (tx, cy, tz), rot_deg=(0.0, rot_y * 1.15, 0.0), bevel=0.05, mat_idx=mat_bronze)


def _add_bronze_zigzag(bm, cx: float, y_front: float, z_mid: float, span_x: float, count: int, amp_z: float, mat_bronze: int = 3) -> None:
    """Repeating bronze chevron/zig-zag inlays across a front fascia wall."""
    step = span_x / max(1, count)
    diag_len = math.hypot(step * 0.55, amp_z)
    angle = math.degrees(math.atan2(amp_z, step * 0.55))
    start_x = cx - span_x * 0.5
    for i in range(count):
        x0 = start_x + (i + 0.25) * step
        x1 = start_x + (i + 0.75) * step
        U.add_box(bm, (diag_len, 0.36, 0.42), (x0, y_front, z_mid), rot_deg=(0.0, -angle, 0.0), bevel=0.02, mat_idx=mat_bronze)
        U.add_box(bm, (diag_len, 0.36, 0.42), (x1, y_front, z_mid), rot_deg=(0.0, angle, 0.0), bevel=0.02, mat_idx=mat_bronze)


def _add_brazier_turret(bm, cx: float, cy: float, z_base: float, scale: float = 1.0, mat_iron: int = 0, mat_bronze: int = 3, mat_magma: int = 4) -> None:
    """Chunky octagonal iron-bronze turret crowned with a blazing magma flame cone."""
    U.add_prism(bm, sides=8, r_bot=1.35 * scale, r_top=1.15 * scale, height=2.2 * scale, center_bot=(cx, cy, z_base), bevel=0.04, mat_idx=mat_iron)
    U.add_prism(bm, sides=8, r_bot=1.22 * scale, r_top=1.58 * scale, height=0.95 * scale, center_bot=(cx, cy, z_base + 2.2 * scale), bevel=0.04, mat_idx=mat_bronze)
    U.add_prism(bm, sides=8, r_bot=1.24 * scale, r_top=0.18 * scale, height=1.85 * scale, center_bot=(cx, cy, z_base + 3.05 * scale), mat_idx=mat_magma)


def _add_exhaust_pipe(bm, side: float, start_x: float, cy: float, z_bot: float, mat_iron: int = 0, mat_bronze: int = 3) -> None:
    """Heavy industrial elbow exhaust pipe climbing along Tier 2/3 flank."""
    out_x = start_x + side * 2.4
    # Lower horizontal elbow sticking out of hall
    U.add_box(bm, (3.2, 1.85, 1.85), (start_x + side * 1.2, cy, z_bot), bevel=0.08, mat_idx=mat_iron)
    # Angled mid riser
    U.add_prism(bm, sides=8, r_bot=1.05, r_top=0.98, height=5.8, center_bot=(out_x, cy, z_bot + 0.5), bevel=0.04, mat_idx=mat_iron)
    # Bronze clamp collar & flared chimney lip
    U.add_prism(bm, sides=8, r_bot=1.15, r_top=1.15, height=0.55, center_bot=(out_x, cy, z_bot + 3.0), mat_idx=mat_bronze)
    U.add_prism(bm, sides=8, r_bot=1.02, r_top=1.32, height=0.95, center_bot=(out_x, cy, z_bot + 6.2), bevel=0.04, mat_idx=mat_bronze)


def main() -> None:
    U.reset_scene()
    m_iron = U.make_textured_material(
        "CitadelIron", "cooled_basalt_albedo.png", tint=(0.58, 0.62, 0.68, 1.0), roughness=0.72, metallic=0.35
    )
    m_stone = U.make_textured_material(
        "CitadelStone", "stone_wall_albedo.png", tint=(0.62, 0.60, 0.58, 1.0), roughness=0.86
    )
    m_floor = U.make_textured_material(
        "CitadelFloor", "stone_floor_albedo.png", tint=(0.76, 0.75, 0.74, 1.0), roughness=0.82
    )
    m_bronze = U.make_solid_material(
        "CitadelBronze", color=(0.64, 0.44, 0.22, 1.0), roughness=0.40, metallic=0.80
    )
    m_magma = U.make_solid_material(
        "MagmaCore",
        color=(1.0, 0.60, 0.08, 1.0),
        roughness=0.22,
        emission_color=(1.0, 0.44, 0.05, 1.0),
        emission_strength=3.2,
    )

    bm = bmesh.new()

    # =========================================================================
    # 1. CENTRAL ZIGGURAT FOUNDATION, PLINTH & FORECOURT STAIRS (Z = -10..+2.4)
    # =========================================================================
    # Deep basalt foundation skirt anchoring into mountain flank
    U.add_box(bm, (34.4, 21.6, 10.0), (0.0, -1.2, -5.0), bevel=0.15, mat_idx=0)
    # Grand stepped stone terrace plinth (34 x 20 x 2.4 m above Z=0)
    U.add_box(bm, (34.0, 20.0, 1.2), (0.0, -0.8, 0.6), bevel=0.10, mat_idx=2)
    U.add_box(bm, (31.6, 17.6, 1.2), (0.0, -1.4, 1.8), bevel=0.08, mat_idx=1)

    # Grand Forecourt Stairway (+Y front) leading up to a landing in front of the central gate opening.
    # Landing Y = +7.0..+11.0 at Z = 2.4, 8 steps down to Z = 0 at Y = +15.0.
    U.add_box(bm, (10.4, 4.2, 2.4), (0.0, 8.9, 1.2), bevel=0.04, mat_idx=2)
    for s in range(8):
        top = STAIR_RISE * (s + 1)
        front = STAIR_FRONT - s * STAIR_TREAD
        U.add_box(bm, (10.4, front - 10.9, top), (0.0, (front + 10.9) * 0.5, top * 0.5), bevel=0.03, mat_idx=2)
    for sx in (-5.8, 5.8):
        # Stepped parapets: high block beside the landing, low block carrying the brazier turret
        U.add_box(bm, (1.2, 4.6, 3.3), (sx, 9.9, 1.65), bevel=0.06, mat_idx=1)
        U.add_box(bm, (1.5, 4.8, 0.3), (sx, 9.9, 3.4), bevel=0.04, mat_idx=0)
        U.add_box(bm, (1.2, 3.3, 1.9), (sx, 13.7, 0.95), bevel=0.06, mat_idx=1)
        U.add_box(bm, (1.5, 3.5, 0.28), (sx, 13.75, 1.98), bevel=0.04, mat_idx=0)
        _add_brazier_turret(bm, sx, 14.5, 2.1, scale=0.66, mat_iron=0, mat_bronze=3, mat_magma=4)

    # Two bronze-rimmed magma cauldrons on stone bases flanking the stairway (the axis to the gate stays clear)
    for cx in (-CAULDRON_X, CAULDRON_X):
        U.add_prism(bm, sides=8, r_bot=2.5, r_top=2.3, height=0.5, center_bot=(cx, CAULDRON_Y, 0.0), rot_deg=(0.0, 0.0, 22.5), bevel=0.05, mat_idx=2)
        U.add_prism(bm, sides=12, r_bot=1.55, r_top=2.0, height=1.5, center_bot=(cx, CAULDRON_Y, 0.5), bevel=0.04, mat_idx=0)
        U.add_prism(bm, sides=12, r_bot=2.1, r_top=2.1, height=0.26, center_bot=(cx, CAULDRON_Y, 1.9), mat_idx=3)
        U.add_prism(bm, sides=12, r_bot=1.72, r_top=1.72, height=0.18, center_bot=(cx, CAULDRON_Y, 2.05), mat_idx=4)

    # =========================================================================
    # 2. TIER 1 FOUNDRY HULL (Z = 2.4..14.5, 32 x 18 m)
    # =========================================================================
    # The front 5 m is split around the central gate opening (X = +-3.8, Z = 2.4..10.6): `mountain_forge_gate`
    # (frame, doors, seal slab) is placed in it by the map at world CITADEL_POS + (0, 2.4, 6.9).
    U.add_box(bm, (31.0, 12.0, 12.0), (0.0, -4.1, 8.4), mat_idx=1)
    side_w = 15.5 - GATE_HALF_W
    for sx in (-1.0, 1.0):
        U.add_box(bm, (side_w, 5.0, 12.0), (sx * (GATE_HALF_W + side_w * 0.5), 4.4, 8.4), mat_idx=1)
    U.add_box(bm, (GATE_HALF_W * 2.0, 5.0, 14.4 - GATE_TOP), (0.0, 4.4, (14.4 + GATE_TOP) * 0.5), mat_idx=1)
    # Massive corner iron armor pylons
    for sx in (-14.2, 14.2):
        for sy in (5.8, -8.8):
            U.add_box(bm, (4.2, 4.2, 12.4), (sx, sy, 8.6), bevel=0.10, mat_idx=0)
    # Diagonal riveted iron buttresses on front & sides
    for sx in (-11.2, -5.6, 5.6, 11.2):
        U.add_box(bm, (1.7, 3.2, 11.4), (sx, 7.2, 7.6), rot_deg=(-15.0, 0.0, 0.0), bevel=0.06, mat_idx=0)
    for sx in (-15.8, 15.8):
        for sy in (-4.8, 1.8):
            rot_y = 14.0 if sx < 0 else -14.0
            U.add_box(bm, (2.6, 1.7, 10.8), (sx, sy, 7.5), rot_deg=(0.0, rot_y, 0.0), bevel=0.06, mat_idx=0)

    # 2 Recessed Glowing Furnace-Maw Bays on Tier 1 Front (Y = +6.95), the gate stands between them
    for ax, aw, ah in ((-8.4, 4.4, 6.2), (8.4, 4.4, 6.2)):
        U.add_box(bm, (1.05, 1.35, ah), (ax - aw * 0.5 - 0.5, 7.05, 2.4 + ah * 0.5), bevel=0.05, mat_idx=0)
        U.add_box(bm, (1.05, 1.35, ah), (ax + aw * 0.5 + 0.5, 7.05, 2.4 + ah * 0.5), bevel=0.05, mat_idx=0)
        U.add_box(bm, (aw + 2.2, 1.45, 1.35), (ax, 7.05, 2.4 + ah + 0.35), bevel=0.06, mat_idx=3)
        U.add_box(bm, (aw, 0.45, ah - 0.15), (ax, 6.92, 2.4 + ah * 0.5), mat_idx=4)
        # Heavy vertical iron grate mullions across the glowing maw
        mullion_xs = (-2.2, 0.0, 2.2) if aw > 6.0 else (0.0,)
        for mx in mullion_xs:
            U.add_box(bm, (0.55, 0.65, ah - 0.2), (ax + mx, 7.22, 2.4 + ah * 0.5), bevel=0.03, mat_idx=0)

    _add_bronze_zigzag(bm, 0.0, 7.08, 12.8, 22.0, 8, 0.72, mat_bronze=3)
    _add_anvil_horn_eaves(bm, 0.0, -1.6, 14.5, 31.0, 17.0, 1.35, flare=1.6, mat_iron=0, mat_bronze=3)

    # =========================================================================
    # 3. TIER 2 SMELTER HALL (Z = 14.5..25.5, 24 x 15 m)
    # =========================================================================
    U.add_box(bm, (23.6, 14.4, 10.6), (0.0, -1.8, 19.9), bevel=0.14, mat_idx=0)
    for sx in (-10.6, 10.6):
        U.add_box(bm, (3.2, 3.2, 10.8), (sx, 4.4, 20.0), bevel=0.08, mat_idx=1)
        U.add_box(bm, (3.2, 3.2, 10.8), (sx, -7.8, 20.0), bevel=0.08, mat_idx=1)
    for sx in (-6.8, 6.8):
        U.add_box(bm, (1.5, 2.4, 9.6), (sx, 5.7, 19.3), rot_deg=(-13.0, 0.0, 0.0), bevel=0.05, mat_idx=1)

    # 3 Horizontal Glowing Smelter Vents on Tier 2 Front (Y = +5.45)
    for vx, vw, vh in ((0.0, 7.8, 4.4), (-7.0, 3.4, 3.4), (7.0, 3.4, 3.4)):
        U.add_box(bm, (vw + 1.1, 0.90, vh + 0.9), (vx, 5.42, 19.8), bevel=0.05, mat_idx=1)
        U.add_box(bm, (vw, 0.42, vh), (vx, 5.75, 19.8), mat_idx=4)
        U.add_box(bm, (vw + 0.3, 0.48, 0.42), (vx, 5.82, 19.8), mat_idx=0)
        if vw > 5.0:
            for mx in (-1.9, 1.9):
                U.add_box(bm, (0.42, 0.48, vh + 0.2), (vx + mx, 5.82, 19.8), mat_idx=0)

    # Heavy curved exhaust pipes on Tier 2 outer flanks
    for side in (-1.0, 1.0):
        _add_exhaust_pipe(bm, side, side * 11.4, -3.2, 17.6, mat_iron=0, mat_bronze=3)
        _add_exhaust_pipe(bm, side, side * 11.4, 1.2, 17.6, mat_iron=0, mat_bronze=3)

    _add_bronze_zigzag(bm, 0.0, 5.52, 23.6, 17.6, 6, 0.65, mat_bronze=3)
    _add_anvil_horn_eaves(bm, 0.0, -1.8, 25.5, 23.6, 14.4, 1.25, flare=1.45, mat_iron=0, mat_bronze=3)

    # =========================================================================
    # 4. TIER 3 UPPER DECK & 4 BRAZIER TURRETS (Z = 25.5..34.0, 17 x 11.5 m)
    # =========================================================================
    U.add_box(bm, (16.8, 11.4, 8.2), (0.0, -2.0, 29.8), bevel=0.12, mat_idx=1)
    for vx, vw in ((0.0, 5.2), (-4.8, 2.2), (4.8, 2.2)):
        U.add_box(bm, (vw + 0.8, 0.65, 3.6), (vx, 3.72, 29.8), bevel=0.04, mat_idx=0)
        U.add_box(bm, (vw, 0.32, 2.8), (vx, 3.92, 29.8), mat_idx=4)
    _add_anvil_horn_eaves(bm, 0.0, -2.0, 34.0, 16.8, 11.4, 1.15, flare=1.25, mat_iron=0, mat_bronze=3)

    # 4 Flame-spouting corner brazier turrets crowning Tier 3 roof
    for sx in (-8.2, 8.2):
        for sy in (-7.4, 3.2):
            _add_brazier_turret(bm, sx, sy, 34.4, scale=1.1, mat_iron=0, mat_bronze=3, mat_magma=4)

    # Twin flanking tall smelter chimneys rising from Tier 2 side wings
    for sx in (-10.6, 10.6):
        U.add_prism(bm, sides=8, r_bot=1.75, r_top=1.32, height=12.6, center_bot=(sx, -4.2, 26.0), bevel=0.05, mat_idx=0)
        U.add_prism(bm, sides=8, r_bot=1.42, r_top=1.82, height=1.25, center_bot=(sx, -4.2, 38.4), bevel=0.04, mat_idx=3)
        U.add_prism(bm, sides=8, r_bot=1.18, r_top=1.18, height=0.35, center_bot=(sx, -4.2, 39.4), mat_idx=4)

    # =========================================================================
    # 5. CROWNING BLAST-FURNACE DRUM, SPOKED GEAR PORTHOLE & MAIN STACK (Z = 34..46.5 m)
    # =========================================================================
    drum_y = -2.2
    U.add_prism(bm, sides=12, r_bot=6.6, r_top=6.2, height=8.0, center_bot=(0.0, drum_y, 34.0), bevel=0.08, mat_idx=0)
    # Two bronze rivet hoops wrapping the blast-furnace drum
    U.add_prism(bm, sides=12, r_bot=6.82, r_top=6.78, height=0.65, center_bot=(0.0, drum_y, 35.4), mat_idx=3)
    U.add_prism(bm, sides=12, r_bot=6.58, r_top=6.54, height=0.65, center_bot=(0.0, drum_y, 40.4), mat_idx=3)

    # Giant Spoked Gear Boiler Porthole on Front of Blast Drum (center (0, +4.25, 38.0))
    por_y = drum_y + 6.45
    por_z = 38.0
    # Magma disc core (cylinder axis oriented along +Y via rot_deg=(-90, 0, 0))
    U.add_prism(bm, sides=16, r_bot=3.15, r_top=3.15, height=0.55, center_bot=(0.0, por_y - 0.15, por_z), rot_deg=(-90.0, 0.0, 0.0), mat_idx=4)
    # Bronze ring segments & 12 gear cog teeth around circumference
    for i in range(12):
        ang = i * (2.0 * math.pi / 12.0)
        ang_deg = math.degrees(ang)
        gx = math.sin(ang) * 3.25
        gz = por_z + math.cos(ang) * 3.25
        U.add_box(bm, (1.55, 0.85, 0.65), (gx, por_y + 0.05, gz), rot_deg=(0.0, ang_deg, 0.0), bevel=0.03, mat_idx=3)
        # Outer gear cog tooth
        tx = math.sin(ang) * 3.85
        tz = por_z + math.cos(ang) * 3.85
        U.add_box(bm, (0.72, 0.72, 0.72), (tx, por_y + 0.05, tz), rot_deg=(0.0, ang_deg, 0.0), bevel=0.03, mat_idx=0)
    # 6 Radial boiler grate spokes + central bronze boss
    for i in range(3):
        ang_deg = i * 60.0
        U.add_box(bm, (0.48, 0.60, 6.2), (0.0, por_y + 0.25, por_z), rot_deg=(0.0, ang_deg, 0.0), bevel=0.02, mat_idx=0)
    U.add_prism(bm, sides=8, r_bot=0.95, r_top=0.82, height=0.75, center_bot=(0.0, por_y + 0.15, por_z), rot_deg=(-90.0, 0.0, 0.0), mat_idx=3)

    # Flared Central Smokestack Crown (Z = 42.0..46.5 m -> world Y = 75.5 m!)
    U.add_prism(bm, sides=10, r_bot=4.4, r_top=3.4, height=3.2, center_bot=(0.0, drum_y, 42.0), bevel=0.06, mat_idx=1)
    U.add_prism(bm, sides=10, r_bot=3.5, r_top=4.3, height=1.35, center_bot=(0.0, drum_y, 45.15), bevel=0.05, mat_idx=3)
    U.add_prism(bm, sides=10, r_bot=3.35, r_top=3.35, height=0.25, center_bot=(0.0, drum_y, 46.28), mat_idx=4)

    # =========================================================================
    # 6. WEST WING ARCHWAY STRADDLING SongDungNham_KheLoRen (X = +15.0..+32.5, centered +23.0)
    # =========================================================================
    # Deep foundation piers leaving X = +17.5..+28.5 open (11 m wide x 14 m tall vaulted arch)
    # Inner pier connected to Central Ziggurat (X = +14.1..+17.5, Z = -14..+14)
    U.add_box(bm, (3.4, 15.0, 28.0), (15.8, -0.8, 0.0), bevel=0.10, mat_idx=1)
    # Outer pier grounded West of KheLoRen (X = +27.9..+32.5, Z = -14..+14)
    U.add_box(bm, (4.6, 15.6, 28.5), (30.2, -0.8, 0.25), bevel=0.12, mat_idx=0)
    U.add_box(bm, (5.4, 16.4, 1.4), (30.2, -0.8, 14.5), bevel=0.08, mat_idx=3)

    # Arch haunch corbels framing the 11m lava channel beneath
    for px, ang in ((18.2, -32.0), (27.8, 32.0)):
        U.add_box(bm, (3.2, 13.8, 2.2), (px, -0.8, 11.6), rot_deg=(0.0, ang, 0.0), bevel=0.06, mat_idx=1)

    # Heavy Arch Bridge Deck & Wing Foundry Hall spanning over the lava (X = +15.0..+31.8, Z = 13.0..25.5)
    U.add_box(bm, (17.2, 14.4, 2.6), (23.2, -0.8, 14.0), bevel=0.10, mat_idx=0)
    U.add_box(bm, (15.4, 12.6, 9.8), (23.2, -1.0, 20.2), bevel=0.12, mat_idx=1)
    # Glowing foundry slits facing South (+Y) on West Wing
    for fx in (20.2, 26.2):
        U.add_box(bm, (3.4, 0.75, 4.6), (fx, 5.32, 20.2), bevel=0.04, mat_idx=0)
        U.add_box(bm, (2.4, 0.35, 3.6), (fx, 5.56, 20.2), mat_idx=4)
    _add_bronze_zigzag(bm, 23.2, 5.42, 14.2, 14.0, 5, 0.55, mat_bronze=3)
    _add_anvil_horn_eaves(bm, 23.2, -1.0, 25.5, 15.4, 12.6, 1.15, flare=1.35, mat_iron=0, mat_bronze=3)
    # Tall smelter chimney on West Wing outer corner
    U.add_prism(bm, sides=8, r_bot=1.85, r_top=1.40, height=11.0, center_bot=(29.2, -2.5, 25.8), bevel=0.05, mat_idx=0)
    U.add_prism(bm, sides=8, r_bot=1.50, r_top=1.92, height=1.15, center_bot=(29.2, -2.5, 36.6), mat_idx=3)
    U.add_prism(bm, sides=8, r_bot=1.25, r_top=1.25, height=0.25, center_bot=(29.2, -2.5, 37.65), mat_idx=4)

    # =========================================================================
    # 7. EAST WING SLAG-SPOUT FOUNDRY FEEDING ThacDungNham_NuiLua1 (X = -31.0..-15.0)
    # =========================================================================
    # Deep anchored stone/iron wing hall reaching forward to Y = +16.5 (world Z = -44.5)
    U.add_box(bm, (15.0, 23.6, 26.0), (-23.0, 1.4, -1.0), bevel=0.14, mat_idx=0)
    U.add_box(bm, (14.2, 21.8, 13.5), (-23.0, 1.4, 18.7), bevel=0.12, mat_idx=1)
    # Glowing upper smelter arch feeding the slag trough at (X=-23.0, Y=+12.3, Z=21.2)
    U.add_box(bm, (6.2, 1.10, 6.2), (-23.0, 12.32, 21.6), bevel=0.05, mat_idx=0)
    U.add_box(bm, (4.8, 0.48, 4.8), (-23.0, 12.68, 21.4), mat_idx=4)

    # Massive Bronze-Rimmed Cantilevered Slag Discharge Trough (spills at X=-23.0, Y=+17.0, Z=19.0 -> world (212, 48, -44)!)
    U.add_box(bm, (6.4, 5.8, 1.4), (-23.0, 15.0, 18.2), bevel=0.08, mat_idx=0)
    for tx in (-25.9, -20.1):
        U.add_box(bm, (0.95, 5.6, 2.2), (tx, 15.0, 19.8), bevel=0.05, mat_idx=3)
    # Glowing molten slag bed flowing out trough lip
    U.add_box(bm, (4.8, 5.4, 0.75), (-23.0, 15.2, 19.15), mat_idx=4)
    # Supporting diagonal bracket under slag trough
    U.add_box(bm, (4.4, 5.2, 1.8), (-23.0, 13.8, 15.8), rot_deg=(28.0, 0.0, 0.0), bevel=0.06, mat_idx=0)

    # Anvil-horn roof eaves & corner chimney crowning the East Wing Foundry
    _add_anvil_horn_eaves(bm, -23.0, 1.4, 25.5, 14.2, 21.8, 1.20, flare=1.40, mat_iron=0, mat_bronze=3)
    U.add_prism(bm, sides=8, r_bot=1.95, r_top=1.45, height=12.0, center_bot=(-27.8, -4.0, 25.8), bevel=0.05, mat_idx=0)
    U.add_prism(bm, sides=8, r_bot=1.55, r_top=1.98, height=1.25, center_bot=(-27.8, -4.0, 37.6), mat_idx=3)
    U.add_prism(bm, sides=8, r_bot=1.30, r_top=1.30, height=0.25, center_bot=(-27.8, -4.0, 38.72), mat_idx=4)

    U.new_mesh_object("CalderaForgeCitadel", bm, [m_iron, m_stone, m_floor, m_bronze, m_magma], uv_scale=0.14)
    U.finalize_and_export(HERE, "caldera_forge_citadel", ground_z=False)


if __name__ == "__main__":
    main()
