"""
Tạo asset 3D: Wind Fireball Brazier (Trụ Pháo Lửa Dẫn Gió — Fireball Turret Brazier)
Thư mục nguồn: assets/models/desert/wind_fireball_brazier/
Tái sử dụng bộ texture sa mạc từ ../wind_flame_brazier/:
  - tex_brazier_sandstone.png
  - tex_brazier_bronze.png
  - tex_brazier_ember_flame.png
Đầu ra:
  - wind_fireball_brazier.blend, wind_fireball_brazier.glb
Cấu trúc node trong .glb:
  - PedestalBase: bệ bát giác sa thạch bậc thang + cổ xoay đồng (z = 0.00..1.08m)
  - TurretHead: cụm đầu pháo đồng có 2 má khớp xoay, buồng đốt sau, nòng pháo bát giác vươn hướng +Y (Blender) / -Z (Godot),
    miệng nòng loe hốc lửa & vây ngắm phía trên (local pivot tại z=0, đặt ở z=1.08m -> tổng cao ~1.64m ngang trụ quạt).
"""
from __future__ import annotations

import math
import os
import sys

try:
    import bpy
    import bmesh
    from mathutils import Matrix, Vector
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

HERE = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.abspath(os.path.join(HERE, "..", "wind_flame_brazier"))


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(
    name: str,
    img_path: str,
    roughness: float,
    tint: tuple[float, float, float, float],
    metallic: float = 0.0,
    emit_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path, check_existing=True)
    if not tx.image.packed_file:
        tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emit_strength > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tx.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def _clamp_uv(u: float, v: float, vmin: float = 0.02, vmax: float = 0.98) -> tuple[float, float]:
    return (u, max(vmin, min(vmax, v)))


def _add_oct_frustum_z(
    bm,
    uv_layer,
    z_rings: list[tuple[float, float]],
    mat_indices: list[int],
    uv_v_ranges: list[tuple[float, float]],
    segs: int = 8,
    rot_offset: float = math.pi / 8.0,
    cap_bottom: bool = True,
    cap_top: bool = True,
) -> None:
    rings = []
    angles = [rot_offset + 2.0 * math.pi * i / segs for i in range(segs)]
    for z, r in z_rings:
        ring = [bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for a in angles]
        rings.append(ring)

    for k in range(len(rings) - 1):
        r0 = rings[k]
        r1 = rings[k + 1]
        mat_i = mat_indices[k]
        v0, v1 = uv_v_ranges[k]
        for i in range(segs):
            ni = (i + 1) % segs
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            f.material_index = mat_i
            u0 = (i / segs) * 2.0
            u1 = ((i + 1) / segs) * 2.0
            for lp, uv_val in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                lp[uv_layer].uv = uv_val

    if cap_bottom:
        f_bot = bm.faces.new(list(reversed(rings[0])))
        f_bot.material_index = mat_indices[0]
        for lp in f_bot.loops:
            co = lp.vert.co
            lp[uv_layer].uv = _clamp_uv(0.5 + co.x * 0.45, 0.25 + co.y * 0.14, 0.05, 0.65)
    if cap_top:
        f_top = bm.faces.new(rings[-1])
        f_top.material_index = mat_indices[-1]
        for lp in f_top.loops:
            co = lp.vert.co
            lp[uv_layer].uv = _clamp_uv(0.5 + co.x * 0.45, 0.35 + co.y * 0.14, 0.10, 0.65)


def _add_oct_barrel_y(
    bm,
    uv_layer,
    y_rings: list[tuple[float, float]],
    mat_indices: list[int],
    uv_v_ranges: list[tuple[float, float]],
    z_center: float,
    segs: int = 8,
    rot_offset: float = math.pi / 8.0,
    cap_back: bool = True,
    cap_front: bool = True,
) -> None:
    """Build octagonal barrel rings along +Y axis (forward in Blender -> -Z in Godot)."""
    rings = []
    angles = [rot_offset + 2.0 * math.pi * i / segs for i in range(segs)]
    for y, r in y_rings:
        ring = [bm.verts.new((r * math.cos(a), y, z_center + r * math.sin(a))) for a in angles]
        rings.append(ring)

    for k in range(len(rings) - 1):
        r0 = rings[k]
        r1 = rings[k + 1]
        mat_i = mat_indices[k]
        v0, v1 = uv_v_ranges[k]
        for i in range(segs):
            ni = (i + 1) % segs
            f = bm.faces.new((r0[i], r1[i], r1[ni], r0[ni]))
            f.material_index = mat_i
            u0 = (i / segs) * 2.0
            u1 = ((i + 1) / segs) * 2.0
            for lp, uv_val in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                lp[uv_layer].uv = uv_val

    if cap_back:
        f_b = bm.faces.new(rings[0])
        f_b.material_index = mat_indices[0]
        for lp in f_b.loops:
            lp[uv_layer].uv = (0.5, 0.5)
    if cap_front:
        f_f = bm.faces.new(list(reversed(rings[-1])))
        f_f.material_index = mat_indices[-1]
        for lp in f_f.loops:
            lp[uv_layer].uv = (0.5, 0.5)


def _add_box(
    bm,
    uv_layer,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    mat_idx: int,
    uv_rect: tuple[float, float, float, float] = (0.1, 0.1, 0.9, 0.9),
) -> None:
    cx, cy, cz = center
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    corners = [
        (cx - hx, cy - hy, cz - hz),
        (cx + hx, cy - hy, cz - hz),
        (cx + hx, cy + hy, cz - hz),
        (cx - hx, cy + hy, cz - hz),
        (cx - hx, cy - hy, cz + hz),
        (cx + hx, cy - hy, cz + hz),
        (cx + hx, cy + hy, cz + hz),
        (cx - hx, cy + hy, cz + hz),
    ]
    vs = [bm.verts.new(p) for p in corners]
    faces_idx = [
        (0, 3, 2, 1),
        (4, 5, 6, 7),
        (0, 1, 5, 4),
        (2, 3, 7, 6),
        (1, 2, 6, 5),
        (3, 0, 4, 7),
    ]
    u0, v0, u1, v1 = uv_rect
    for fi in faces_idx:
        f = bm.faces.new([vs[idx] for idx in fi])
        f.material_index = mat_idx
        for lp, uv_val in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
            lp[uv_layer].uv = uv_val


def build_pedestal_base(bm, uv_layer) -> None:
    """Bệ trụ sa thạch bát giác bậc thang + rãnh soi + cổ xoay đồng (z = 0.0..1.08m)."""
    # mat indices: 0 = sandstone, 1 = sandstone_rune, 2 = bronze, 3 = ember
    # 1. Bậc đáy (z = 0.00..0.34m)
    _add_oct_frustum_z(
        bm,
        uv_layer,
        z_rings=[
            (0.00, 0.86),
            (0.14, 0.83),
            (0.18, 0.74),
            (0.28, 0.70),
            (0.34, 0.62),
        ],
        mat_indices=[0, 0, 0, 0],
        uv_v_ranges=[(0.02, 0.22), (0.22, 0.30), (0.30, 0.48), (0.48, 0.60)],
        cap_bottom=True,
        cap_top=True,
    )
    # 2. Thân trụ soi rãnh bát giác (z = 0.32..0.84m)
    segs = 24
    shaft_profile = [
        (0.32, 0.56, 0.015),
        (0.42, 0.49, 0.032),
        (0.64, 0.45, 0.036),
        (0.82, 0.48, 0.026),
        (0.86, 0.52, 0.012),
    ]
    rings = []
    for z, r_out, depth in shaft_profile:
        ring = []
        for i in range(segs):
            ang = math.pi * 0.5 + (i - 1) * (2.0 * math.pi / segs)
            r = r_out - (depth if (i % 3 == 1) else 0.0)
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        r0, r1 = rings[k], rings[k + 1]
        v0 = 0.14 + (k / (len(rings) - 1)) * 0.52
        v1 = 0.14 + ((k + 1) / (len(rings) - 1)) * 0.52
        for i in range(segs):
            ni = (i + 1) % segs
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            f.material_index = 0
            u0 = (i / segs) * 2.0
            u1 = ((i + 1) / segs) * 2.0
            for lp, uv_val in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                lp[uv_layer].uv = uv_val

    # 3. Đai rune phát sáng + cổ xoay đồng (z = 0.84..1.08m)
    _add_oct_frustum_z(
        bm,
        uv_layer,
        z_rings=[
            (0.84, 0.52),
            (0.87, 0.58),
            (0.875, 0.545),
            (0.965, 0.545),
            (0.97, 0.595),
            (1.00, 0.62),
            (1.06, 0.58),
            (1.08, 0.52),
        ],
        mat_indices=[0, 1, 1, 1, 2, 2, 2],
        uv_v_ranges=[
            (0.54, 0.64),
            (0.73, 0.76),
            (0.76, 0.96),
            (0.96, 0.99),
            (0.15, 0.45),
            (0.45, 0.78),
            (0.78, 0.92),
        ],
        cap_bottom=False,
        cap_top=True,
    )


def build_turret_head(bm, uv_layer) -> None:
    """
    Đầu pháo lửa xoay được quanh trục Z tại local z=0 (tương ứng y=1.08m trong Godot).
    Nòng pháo hướng +Y (Blender) -> -Z (Godot). Tổng cao ở z_local = +0.58m -> tổng ~1.66m.
    """
    # mat indices: 0 = sandstone, 1 = sandstone_rune, 2 = bronze, 3 = ember
    Z_BARREL = 0.24

    # 1. Đĩa trục xoay phía dưới đầu pháo (z = 0.00..0.10m)
    _add_oct_frustum_z(
        bm,
        uv_layer,
        z_rings=[
            (0.00, 0.50),
            (0.04, 0.53),
            (0.10, 0.46),
        ],
        mat_indices=[2, 2],
        uv_v_ranges=[(0.2, 0.5), (0.5, 0.8)],
        cap_bottom=True,
        cap_top=True,
    )

    # 2. Hai má đỡ khớp xoay trái/phải (trunnion cheeks) giữ nòng pháo
    for sx in (-1.0, 1.0):
        _add_box(bm, uv_layer, (sx * 0.37, -0.02, 0.22), (0.14, 0.46, 0.28), 2, (0.15, 0.25, 0.85, 0.75))
        _add_box(bm, uv_layer, (sx * 0.45, -0.02, 0.24), (0.06, 0.20, 0.18), 1, (0.2, 0.76, 0.8, 0.95))

    # 3. Nòng pháo bát giác vươn +Y từ buồng sau (y = -0.44m) ra miệng nòng loe (y = +0.96m)
    _add_oct_barrel_y(
        bm,
        uv_layer,
        y_rings=[
            (-0.44, 0.22),   # Đuôi buồng khóa nòng
            (-0.36, 0.33),
            (-0.08, 0.34),   # Thân buồng lửa dày
            (0.06, 0.28),
            (0.10, 0.31),    # Đai đồng 1
            (0.18, 0.31),
            (0.20, 0.24),    # Ống nòng
            (0.46, 0.23),
            (0.48, 0.275),   # Đai đồng 2
            (0.55, 0.275),
            (0.57, 0.22),
            (0.72, 0.23),
            (0.84, 0.31),    # Loa miệng nòng kiểu kèn/lưỡi sen
            (0.95, 0.36),    # Vành miệng nòng rộng
            (0.96, 0.27),    # Gờ miệng
        ],
        mat_indices=[2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2],
        uv_v_ranges=[
            (0.10, 0.30),
            (0.30, 0.75),
            (0.75, 0.90),
            (0.20, 0.45),
            (0.45, 0.85),
            (0.25, 0.55),
            (0.15, 0.65),
            (0.40, 0.85),
            (0.20, 0.70),
            (0.25, 0.65),
            (0.15, 0.55),
            (0.35, 0.85),
            (0.55, 0.95),
            (0.75, 0.95),
        ],
        z_center=Z_BARREL,
        cap_back=True,
        cap_front=False,
    )

    # 4. Lòng nòng phát sáng ở miệng pháo (thụt vào trong y = 0.96 -> 0.70m)
    _add_oct_barrel_y(
        bm,
        uv_layer,
        y_rings=[
            (0.70, 0.14),
            (0.86, 0.20),
            (0.96, 0.27),
        ],
        mat_indices=[3, 3],
        uv_v_ranges=[(0.15, 0.55), (0.55, 0.92)],
        z_center=Z_BARREL,
        cap_back=True,
        cap_front=False,
    )

    # 5. Đai họng lửa lộ ở buồng sau trên lưng pháo (để đặt FlameCore phía trên)
    _add_oct_frustum_z(
        bm,
        uv_layer,
        z_rings=[
            (0.46, 0.25),
            (0.54, 0.28),
            (0.56, 0.22),
            (0.52, 0.18),
        ],
        mat_indices=[2, 2, 3],
        uv_v_ranges=[(0.2, 0.6), (0.6, 0.9), (0.2, 0.6)],
        cap_bottom=False,
        cap_top=True,
    )
    # Dịch riêng đai họng lửa về buồng sau (y = -0.18)
    for v in bm.verts:
        if v.co.z >= 0.455 and abs(v.co.x) <= 0.30 and abs(v.co.y) <= 0.30:
            v.co.y -= 0.18

    # 6. Vây ngắm dọc lưng nòng pháo (giúp nhận ra hướng nòng cực rõ từ camera trên cao)
    _add_box(bm, uv_layer, (0.0, 0.46, Z_BARREL + 0.26), (0.08, 0.54, 0.12), 2, (0.2, 0.3, 0.8, 0.8))
    _add_box(bm, uv_layer, (0.0, 0.86, Z_BARREL + 0.34), (0.09, 0.12, 0.12), 1, (0.2, 0.76, 0.8, 0.96))


def _finalize_bmesh_object(name: str, bm, materials: list, collection, loc=(0.0, 0.0, 0.0)) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    for f in bm.faces:
        f.smooth = False

    mesh = bpy.data.meshes.new(f"{name}_mesh")
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = False

    for mat in materials:
        mesh.materials.append(mat)

    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    collection.objects.link(obj)
    return obj


def build_model() -> None:
    sand_p = os.path.join(TEX_DIR, "tex_brazier_sandstone.png")
    bronze_p = os.path.join(TEX_DIR, "tex_brazier_bronze.png")
    flame_p = os.path.join(TEX_DIR, "tex_brazier_ember_flame.png")
    for p in (sand_p, bronze_p, flame_p):
        if not os.path.exists(p):
            raise FileNotFoundError(f"Missing texture: {p}")

    clear_scene()
    col = bpy.context.scene.collection

    mat_sandstone = make_mat("mat_brazier_sandstone", sand_p, roughness=0.88, tint=(0.80, 0.62, 0.39, 1.0), metallic=0.0, emit_strength=0.0)
    mat_sandstone_rune = make_mat("mat_brazier_sandstone_rune", sand_p, roughness=0.55, tint=(0.95, 0.62, 0.22, 1.0), metallic=0.0, emit_strength=1.15)
    mat_bronze = make_mat("mat_brazier_bronze", bronze_p, roughness=0.42, tint=(0.48, 0.36, 0.24, 1.0), metallic=0.72, emit_strength=0.0)
    mat_ember = make_mat("mat_brazier_ember", flame_p, roughness=0.72, tint=(0.95, 0.38, 0.10, 1.0), metallic=0.0, emit_strength=1.25)

    mats = [mat_sandstone, mat_sandstone_rune, mat_bronze, mat_ember]

    bm_base = bmesh.new()
    uv_base = bm_base.loops.layers.uv.verify()
    build_pedestal_base(bm_base, uv_base)
    _finalize_bmesh_object("PedestalBase", bm_base, mats, col, (0.0, 0.0, 0.0))

    bm_turret = bmesh.new()
    uv_turret = bm_turret.loops.layers.uv.verify()
    build_turret_head(bm_turret, uv_turret)
    _finalize_bmesh_object("TurretHead", bm_turret, mats, col, (0.0, 0.0, 1.08))

    blend_path = os.path.join(HERE, "wind_fireball_brazier.blend")
    glb_path = os.path.join(HERE, "wind_fireball_brazier.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=False,
        export_yup=True,
    )
    print("DONE wind_fireball_brazier ->", glb_path)


if __name__ == "__main__":
    if HAS_BPY:
        build_model()
