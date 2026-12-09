"""
10. Colossal Blackrock-Style Ziggurat Caldera Forge Citadel (~63.5 x 31.0 x 46.5 m above deck, -14 m foundation piers)
Monumental Northeast volcano fortress (Method B - Stepped Iron Ziggurat Foundry & Brazier Crown):
  - Central 3-tier iron/basalt ziggurat foundry with upward-curved anvil-horn eaves, diagonal buttresses,
    bronze zig-zag trims, 2 glowing recessed furnace-maw bays beside the central gate opening, heavy curved exhaust pipes,
    4 Tier-3 flame brazier turrets, and crowning 12-sided blast-furnace drum with a spoked gear boiler porthole.
  - West Wing Vaulted Archway (centered X=+23.0 -> world X=166.0) straddling SongDungNham_KheLoRen / ThacDungNham_NuiLua2.
  - East Wing Slag-Spout Foundry (centered X=-23.0 -> world X=212.0, trough at (X=-23.0, Y=+17.0, Z=19.0) -> world (212, 48, -44))
    feeding ThacDungNham_NuiLua1 straight out of a bronze-rimmed cantilevered magma trough.
  - Front faces +Y. The grand gate (door frame, arch, 2 door leaves, 3 seal sockets) and the forge hall behind it are part
    of this one model. Objects exported (Godot animates the small ones, see entities/objects/mountain/mountain_forge_gate.gd):
      CalderaForgeCitadel  every static part: building, stairway, gate frame, forge hall
      DoorLeft / DoorRight door leaves, object origin on the hinge, swing inwards (-Y)
      GateSocket_1..3      3 seal sockets on the bronze shield above the arch
      LavaGlow             furnace lunette above the doors + slits in the jambs (dim when locked, blazing when open)
  - Gate foot = (0, GATE_Y, GATE_Z) = scene origin in Godot.
"""
import math
import os
import sys
import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U

# Central gate opening in the Tier 1 front wall + forecourt (collision in tools/build_mountain_object_scenes.gd matches)
GATE_Y = 6.9        # wall face
GATE_Z = 2.4        # landing level
GATE_HALF_W = 3.8
GATE_TOP = 10.6
DOOR_HALF = 3.5     # half width between the jambs
DOOR_H = 5.8
SPRING = 6.2        # arch springing above the landing
RISE = 1.75
JAMB_W = 1.2
PLATE_TOP = 9.3
ARC_R = (DOOR_HALF * DOOR_HALF + RISE * RISE) / (2.0 * RISE)
ARC_CZ = SPRING + RISE - ARC_R
ARC_A = math.asin(DOOR_HALF / ARC_R)
# Forge hall behind the passage (Y = 1.9 back to -8.8)
HALL_HALF_W = 6.6
HALL_FRONT = 1.9
HALL_BACK = -8.8
HALL_TOP = 13.0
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


def _arc_point(a: float, r: float = ARC_R) -> tuple:
    return math.sin(a) * r, GATE_Z + ARC_CZ + math.cos(a) * r


def _extrude_profile(bm, prof, y_front: float, depth: float, mat_idx: int = 0) -> None:
    """Polygon (x, z) extruded towards -Y."""
    vs = [bm.verts.new((x, y_front, z)) for x, z in prof]
    face = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=(0.0, -depth, 0.0))
    faces = list({f for v in vs + moved for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def _add_gate_frame(bm) -> None:
    """Jambs, segmental arch, transom and bronze shield, built into the Tier 1 front wall (materials of the building)."""
    y, z0 = GATE_Y, GATE_Z
    arc = [_arc_point(-ARC_A + 2.0 * ARC_A * i / 14) for i in range(15)]
    jx = DOOR_HALF + JAMB_W * 0.5
    for sx in (-1.0, 1.0):
        U.add_box(bm, (JAMB_W, 1.8, SPRING), (sx * jx, y + 0.2, z0 + SPRING * 0.5), bevel=0.06, mat_idx=0)
        U.add_box(bm, (JAMB_W + 0.16, 2.1, 0.7), (sx * jx, y + 0.2, z0 + 0.35), bevel=0.05, mat_idx=0)
        for z in (1.5, 4.9):
            U.add_box(bm, (JAMB_W + 0.1, 1.95, 0.36), (sx * jx, y + 0.2, z0 + z), bevel=0.03, mat_idx=5)
            U.add_box(bm, (JAMB_W + 0.16, 2.02, 0.1), (sx * jx, y + 0.2, z0 + z + 0.22), bevel=0.02, mat_idx=3)
        U.add_box(bm, (JAMB_W + 0.18, 2.15, 0.5), (sx * jx, y + 0.2, z0 + SPRING), bevel=0.04, mat_idx=5)
        U.add_box(bm, (JAMB_W + 0.22, 2.22, 0.12), (sx * jx, y + 0.2, z0 + SPRING + 0.3), bevel=0.02, mat_idx=3)
    edge = DOOR_HALF + JAMB_W
    prof = arc + [(edge, z0 + SPRING), (edge, z0 + PLATE_TOP), (-edge, z0 + PLATE_TOP), (-edge, z0 + SPRING)]
    _extrude_profile(bm, prof, y + 0.55, 1.2, 1)
    U.add_box(bm, (2.0 * edge + 0.3, 1.3, 0.4), (0.0, y + 0.1, z0 + PLATE_TOP + 0.1), bevel=0.05, mat_idx=5)
    n = 11
    for i in range(n):
        am = -ARC_A + 2.0 * ARC_A * (i + 0.5) / n
        r_mid = ARC_R + 0.48
        x, z = _arc_point(am, r_mid)
        chord = 2.0 * r_mid * math.sin(ARC_A / n) + 0.05
        U.add_box(bm, (chord, 1.5, 0.96), (x, y + 0.15, z), (0.0, math.degrees(am), 0.0), bevel=0.05, mat_idx=0 if i % 2 else 1)
    U.add_box(bm, (1.0, 1.75, 1.2), (0.0, y + 0.2, z0 + SPRING + RISE + 0.42), bevel=0.06, mat_idx=3)
    # Transom above the doors + bars in front of the furnace lunette
    U.add_box(bm, (2.0 * DOOR_HALF, 0.7, 0.42), (0.0, y - 0.75, z0 + SPRING - 0.2), bevel=0.03, mat_idx=5)
    for k in range(-3, 4):
        x = k * 0.95
        top = ARC_CZ + math.sqrt(ARC_R * ARC_R - x * x)
        U.add_box(bm, (0.2, 0.26, top - SPRING + 0.2), (x, y - 0.55, z0 + (top + SPRING) * 0.5), bevel=0.02, mat_idx=5)
    # Bronze shield with 3 seal sockets
    sz = z0 + PLATE_TOP + 0.35
    U.add_box(bm, (4.6, 0.5, 1.3), (0.0, y + 0.75, sz), bevel=0.06, mat_idx=3)
    for dz in (-0.7, 0.7):
        U.add_box(bm, (4.9, 0.6, 0.16), (0.0, y + 0.75, sz + dz), bevel=0.02, mat_idx=5)
    for i in range(3):
        U.add_prism(bm, 6, 0.5, 0.5, 0.16, ((i - 1) * 1.35, y + 0.95, sz), (-90.0, 0, 0), bevel=0.02, mat_idx=5)


def _add_forge_hall(bm) -> None:
    """What is seen through the open gate: ribbed passage, causeway between two lava channels, pillars, wall furnaces,
    and a stepped dais with the great anvil in front of the main furnace mouth. Everything that matters stays low:
    the cut-scene camera looks down through the 5.8 m high doorway."""
    z0 = GATE_Z
    # Passage (wall thickness): iron ribs + lintels (the walls and the ceiling are the building's own stone)
    for py in (2.3, 1.4):
        for sx in (-1.0, 1.0):
            U.add_box(bm, (0.5, 0.6, 7.8), (sx * 3.65, py, z0 + 3.9), bevel=0.05, mat_idx=0)
            U.add_box(bm, (0.6, 0.7, 0.3), (sx * 3.65, py, z0 + 1.2), bevel=0.03, mat_idx=3)
        U.add_box(bm, (7.6, 0.6, 0.6), (0.0, py, z0 + 7.7), bevel=0.05, mat_idx=0)
    # Causeway paving from the doors to the dais, bronze-inlaid borders
    U.add_box(bm, (6.9, 4.0, 0.06), (0.0, 4.0, z0 + 0.01), mat_idx=2)
    U.add_box(bm, (4.0, 7.6, 0.1), (0.0, -1.9, z0 + 0.03), mat_idx=2)
    for sx in (-1.0, 1.0):
        # Lava channel with iron curbs and grates lying across it
        U.add_box(bm, (1.3, 10.4, 0.1), (sx * 2.75, -3.5, z0 + 0.02), mat_idx=4)
        U.add_box(bm, (0.22, 10.4, 0.3), (sx * 2.06, -3.5, z0 + 0.1), bevel=0.03, mat_idx=0)
        U.add_box(bm, (0.22, 10.4, 0.3), (sx * 3.46, -3.5, z0 + 0.1), bevel=0.03, mat_idx=0)
        for gy in range(7):
            U.add_box(bm, (1.3, 0.16, 0.14), (sx * 2.75, 1.0 - gy * 1.45, z0 + 0.16), mat_idx=5)
        # Pillars carrying cross beams
        for py in (-0.4, -3.6, -6.8):
            U.add_box(bm, (1.7, 1.7, 0.6), (sx * 5.2, py, z0 + 0.3), bevel=0.06, mat_idx=2)
            U.add_prism(bm, 8, 0.72, 0.6, 9.2, (sx * 5.2, py, z0 + 0.6), (0, 0, 22.5), bevel=0.04, mat_idx=0)
            for z in (1.3, 3.9, 8.4):
                U.add_prism(bm, 8, 0.82, 0.8, 0.3, (sx * 5.2, py, z0 + z), (0, 0, 22.5), mat_idx=3)
        # Furnace mouths in the side walls between the pillars
        for py in (-2.0, -5.2):
            U.add_box(bm, (0.5, 1.9, 3.4), (sx * 6.5, py, z0 + 1.9), bevel=0.05, mat_idx=0)
            U.add_box(bm, (0.5, 1.3, 2.5), (sx * 6.42, py, z0 + 1.75), mat_idx=4)
            for dy in (-0.35, 0.35):
                U.add_box(bm, (0.5, 0.14, 2.6), (sx * 6.36, py + dy, z0 + 1.75), mat_idx=5)
            U.add_box(bm, (0.7, 2.1, 0.35), (sx * 6.4, py, z0 + 3.5), bevel=0.04, mat_idx=3)
    for py in (-0.4, -3.6, -6.8):
        U.add_box(bm, (12.6, 0.8, 0.8), (0.0, py, z0 + 10.0), bevel=0.06, mat_idx=0)
    # Casting moulds with fresh ingots + a quenching barrel beside the causeway
    for sx, py in ((-1.0, 0.9), (1.0, -2.1)):
        U.add_box(bm, (0.95, 1.3, 0.55), (sx * 4.35, py, z0 + 0.28), bevel=0.05, mat_idx=5)
        for k in (-1, 0, 1):
            U.add_box(bm, (0.65, 0.22, 0.12), (sx * 4.35, py + k * 0.36, z0 + 0.58), mat_idx=4)
    U.add_prism(bm, 10, 0.42, 0.5, 1.0, (4.3, 0.9, z0), bevel=0.03, mat_idx=5)
    U.add_prism(bm, 10, 0.53, 0.53, 0.12, (4.3, 0.9, z0 + 0.8), mat_idx=3)
    # Stepped dais
    U.add_box(bm, (8.6, 3.6, 0.4), (0.0, -7.0, z0 + 0.2), bevel=0.04, mat_idx=2)
    U.add_box(bm, (7.4, 3.0, 0.4), (0.0, -7.3, z0 + 0.6), bevel=0.04, mat_idx=2)
    # Main furnace mouth filling the end wall
    U.add_box(bm, (5.8, 0.4, 6.0), (0.0, -8.65, z0 + 3.8), mat_idx=4)
    for sx in (-1.0, 1.0):
        U.add_box(bm, (1.3, 1.3, 7.4), (sx * 3.4, -8.3, z0 + 4.2), (0.0, -sx * 5.0, 0.0), bevel=0.08, mat_idx=0)
        U.add_box(bm, (1.5, 1.5, 0.4), (sx * 3.6, -8.3, z0 + 1.9), bevel=0.04, mat_idx=3)
        for mx in (0.95, 2.1):
            U.add_box(bm, (0.26, 0.3, 6.0), (sx * mx, -8.35, z0 + 3.8), bevel=0.03, mat_idx=5)
    U.add_box(bm, (8.2, 1.5, 1.2), (0.0, -8.3, z0 + 7.3), bevel=0.08, mat_idx=3)
    U.add_box(bm, (6.0, 0.9, 0.5), (0.0, -8.3, z0 + 1.0), bevel=0.05, mat_idx=0)
    # Great anvil on the dais, a glowing blade on it
    az = z0 + 0.8
    U.add_box(bm, (2.0, 1.3, 0.5), (0.0, -6.7, az + 0.25), bevel=0.06, mat_idx=5)
    U.add_box(bm, (1.1, 0.8, 0.7), (0.0, -6.7, az + 0.8), bevel=0.06, mat_idx=5)
    U.add_box(bm, (2.5, 1.1, 0.6), (0.0, -6.7, az + 1.4), bevel=0.06, mat_idx=5)
    U.add_segment(bm, (1.2, -6.7, az + 1.45), (2.3, -6.7, az + 1.6), 0.34, 0.06, 8, 5)
    U.add_box(bm, (2.1, 0.26, 0.08), (-0.1, -6.65, az + 1.74), (0.0, 0.0, 12.0), mat_idx=4)


def _add_gate_parts(m_iron, m_bronze) -> None:
    """Parts that Godot moves or lights on their own: door leaves, seal sockets, gate fire."""
    m_lava = U.make_solid_material("LavaGlow", color=(1.0, 0.45, 0.08, 1.0), roughness=0.4, emission_color=(1.0, 0.38, 0.05, 1.0), emission_strength=3.0)
    m_glyph = U.make_solid_material("SealGlyph", color=(0.45, 0.95, 1.0, 1.0), roughness=0.25, emission_color=(0.32, 0.9, 1.0, 1.0), emission_strength=2.6)
    for i in range(3):
        bg = bmesh.new()
        U.add_prism(bg, 6, 0.38, 0.38, 0.1, ((i - 1) * 1.35, GATE_Y + 1.07, GATE_Z + PLATE_TOP + 0.35), (-90.0, 0, 0), bevel=0.01)
        U.new_mesh_object(f"GateSocket_{i + 1}", bg, [m_glyph], uv_scale=0.5)
    bl = bmesh.new()
    _extrude_profile(bl, [_arc_point(-ARC_A + 2.0 * ARC_A * i / 14) for i in range(15)], GATE_Y - 0.72, 0.2)
    for sx in (-1.0, 1.0):
        U.add_box(bl, (0.26, 0.12, 2.7), (sx * (DOOR_HALF + JAMB_W * 0.5), GATE_Y + 1.08, GATE_Z + 3.2), bevel=0.02)
    U.new_mesh_object("LavaGlow", bl, [m_lava], uv_scale=0.5)
    door_w = DOOR_HALF - 0.05
    for sx, name in ((-1.0, "DoorLeft"), (1.0, "DoorRight")):
        # Local space: hinge at x = 0, the leaf spreads towards the gate axis (-sx)
        bd = bmesh.new()
        cxl = -sx * door_w * 0.5
        U.add_box(bd, (door_w, 0.35, DOOR_H - 0.05), (cxl, 0, DOOR_H * 0.5 + 0.025), bevel=0.03, mat_idx=0)
        for z in (0.8, 2.9, 5.0):
            U.add_box(bd, (door_w + 0.02, 0.48, 0.32), (cxl, 0, z), bevel=0.02, mat_idx=1)
            for k in range(4):
                U.add_prism(bd, 6, 0.1, 0.07, 0.12, (cxl - sx * (k - 1.5) * door_w * 0.24, 0.24, z), (-90.0, 0, 0), mat_idx=1)
        U.add_box(bd, (0.28, 0.46, DOOR_H - 0.1), (-sx * (door_w - 0.2), 0, DOOR_H * 0.5), bevel=0.02, mat_idx=1)
        U.add_prism(bd, 10, 0.42, 0.42, 0.1, (-sx * (door_w - 0.75), 0.24, 2.9), (-90.0, 0, 0), mat_idx=1)
        ob = U.new_mesh_object(name, bd, [m_iron, m_bronze], uv_scale=0.4)
        ob.location = Vector((sx * DOOR_HALF, GATE_Y - 0.75, GATE_Z))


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
    m_gate_iron = U.make_solid_material("ForgeGateIron", color=(0.2, 0.21, 0.25, 1.0), roughness=0.42, metallic=0.85)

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
    # The front 5 m is split around the central gate opening (X = +-3.8, Z = 2.4..10.6); behind it is the forge hall
    # (X = +-6.6, Y = -8.8..1.9, Z = 2.4..13.0).
    hall_side = 15.5 - HALL_HALF_W
    for sx in (-1.0, 1.0):
        U.add_box(bm, (hall_side, 12.0, 12.0), (sx * (HALL_HALF_W + hall_side * 0.5), -4.1, 8.4), mat_idx=1)
    U.add_box(bm, (HALL_HALF_W * 2.0, HALL_BACK + 10.1, 12.0), (0.0, (HALL_BACK - 10.1) * 0.5, 8.4), mat_idx=1)
    U.add_box(bm, (HALL_HALF_W * 2.0, HALL_FRONT - HALL_BACK, 14.4 - HALL_TOP), (0.0, (HALL_FRONT + HALL_BACK) * 0.5, (14.4 + HALL_TOP) * 0.5), mat_idx=0)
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

    # =========================================================================
    # 8. GRAND GATE & FORGE HALL BEHIND IT
    # =========================================================================
    _add_gate_frame(bm)
    _add_forge_hall(bm)

    U.new_mesh_object("CalderaForgeCitadel", bm, [m_iron, m_stone, m_floor, m_bronze, m_magma, m_gate_iron], uv_scale=0.14)
    _add_gate_parts(m_gate_iron, m_bronze)
    U.finalize_and_export(HERE, "caldera_forge_citadel", ground_z=False)


if __name__ == "__main__":
    main()
