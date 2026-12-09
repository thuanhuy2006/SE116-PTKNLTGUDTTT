"""
Tạo asset 3D: Aqueduct Pillar Straight (Trụ Máng Nước Đá Thẳng - Straight Elevated Aqueduct Arch Pier)
Thư mục nguồn: assets/models/desert/aqueduct_pillar_straight/
Đầu ra:
  - tex_aqueduct_sandstone.png (512x512 đá sa thạch sa mạc phân lớp ấm áp có mạch vữa chạm khắc)
  - tex_aqueduct_moss_trim.png (512x512 nửa trên: vệt rêu ẩm xanh ngọc bích & ngấn nước; nửa dưới: đai kẹp đồng cổ)
  - aqueduct_pillar_straight.blend
  - aqueduct_pillar_straight.glb

Quy cách & Khớp nối máng nước dùng chung (Shared Aqueduct Trough Seam):
  - Kích thước mục tiêu Godot: ~2.10m (X rộng) x ~3.60m (Y cao) x 4.00m (Z dài)
  - Tâm (0, 0) trên mặt phẳng XY, chạy dọc trục Blender Y in [-2.00m, +2.00m]
  - Chạm đất min_z = 0.0 (min_height_godot == 0.0)
  - Mặt đáy lòng máng nước z_blender = 2.80m (bản sàn đáy máng z = 2.55m..2.80m)
  - Rãnh nước hở bên trong rộng 1.00m (x in [-0.50m, +0.50m])
  - Thân máng ngoài rộng 1.60m (x in [-0.80m, +0.80m]), thành máng cao tới z_blender = 3.50m,
    viền mũ đá nhô nhẹ (x in [-0.90m, +0.90m] tại z = 3.50m..3.60m)
  - Hai trụ đế đá sa thạch (x in [-0.95m, +0.95m], đặt tại y = -1.35m & y = +1.35m; chân bệ rộng 2.10m)
    đỡ nhịp vòm La Mã / Sa Mạc vát cạnh phía dưới (z = 1.40m..2.50m) để người chơi đi xuyên qua được
  - Đai kẹp, thanh giằng & giá đỡ góc bằng đồng cổ trên mặt ngoài máng nước
  - Blender 5.2: poly.use_smooth = False, không dùng use_auto_smooth, export_apply=True, export_yup=True
"""
from __future__ import annotations

import math
import os
import subprocess
import sys

import numpy as np

try:
    import bpy
    import bmesh
    from mathutils import Matrix, Vector
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    from PIL import Image, ImageDraw, ImageFilter
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

HERE = os.path.dirname(os.path.abspath(__file__))

# Shared Aqueduct Seam Constants (meters, Blender Z-up)
LEN_Y = 4.00
HALF_Y = LEN_Y * 0.5          # 2.00m
SLAB_BOT_Z = 2.55
BED_Z = 2.80                  # Exact shared trough bed height
INNER_HALF_W = 0.50           # 1.00m open water channel
OUTER_HALF_W = 0.80           # 1.60m outer trough width
WALL_TOP_Z = 3.50
COPING_HALF_W = 0.90          # 1.80m overhanging coping cap
TOP_Z = 3.60                  # Total height 3.60m

PIER_Y_CENTERS = (-1.35, 1.35)
ARCH_HALF_SPAN_Y = 0.88       # 1.76m clear arch span between piers
ARCH_SPRING_Z = 1.40
ARCH_CROWN_Z = 2.50


def _periodic_noise_2d(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    """Sinh nhiễu 2D liền mạch tuần hoàn cả hai chiều U và V."""
    rng = np.random.default_rng(seed)
    gh = max(2, h // scale)
    gw = max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    tiled = np.tile(grid, (3, 3))
    img = Image.fromarray((tiled * 255).astype(np.uint8), mode="L").resize(
        (w * 3, h * 3), Image.Resampling.BICUBIC
    )
    arr = np.asarray(img, dtype=np.float32) / 255.0
    return arr[h : 2 * h, w : 2 * w]


def generate_textures() -> tuple[str, str]:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")

    S = 512
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    u = xx / S
    v_down = yy / S
    v_up = 1.0 - v_down

    # =========================================================================
    # 1. tex_aqueduct_sandstone.png (512x512)
    #    Đá sa thạch sa mạc phân lớp ấm, vân trầm tích & mạch vữa chạm khắc tuần hoàn
    # =========================================================================
    n_lg = _periodic_noise_2d(S, S, 48, 4101)
    n_md = _periodic_noise_2d(S, S, 16, 4102)
    n_fn = _periodic_noise_2d(S, S, 4, 4103)

    # Phân lớp trầm tích sa thạch gợn nhẹ theo phương ngang
    warp = (
        0.022 * np.sin(u * 2.0 * math.pi + n_lg * 2.4)
        + 0.010 * np.cos(u * 4.0 * math.pi - 0.7)
        + (n_lg - 0.5) * 0.032
    )
    strata_coord = v_up + warp
    strata_a = np.sin(strata_coord * 16.0 * math.pi) * 0.5 + 0.5
    strata_b = np.sin(strata_coord * 34.0 * math.pi + 1.1) * 0.5 + 0.5
    strata = 0.65 * strata_a + 0.35 * strata_b

    # Bảng khối đá ashlar 4 hàng x 2 cột so le (100% tuần hoàn U & V)
    row_h = S // 4            # 128px
    col_w = S // 2            # 256px
    row_idx = (yy.astype(np.int32) // row_h) % 4
    x_shift = np.where((row_idx % 2) == 1, col_w // 2, 0)
    col_idx = ((xx.astype(np.int32) + x_shift) // col_w) % 2

    block_tones = np.array(
        [
            [1.02, 0.94],
            [0.95, 1.05],
            [1.04, 0.97],
            [0.92, 1.01],
        ],
        dtype=np.float32,
    )
    btone = block_tones[row_idx, col_idx]

    # Tông sa thạch vàng mật ong ấm áp khớp biome sa mạc
    sr = (0.86 + (strata - 0.5) * 0.14 + (n_md - 0.5) * 0.07 + (n_fn - 0.5) * 0.04) * btone
    sg = (0.64 + (strata - 0.5) * 0.12 + (n_md - 0.5) * 0.06 + (n_fn - 0.5) * 0.03) * btone
    sb = (0.37 + (strata - 0.5) * 0.08 + (n_md - 0.5) * 0.04 + (n_fn - 0.5) * 0.03) * btone

    # Hạt khoáng cát sa thạch tự nhiên
    pit = (n_fn < 0.10).astype(np.float32) * 0.07
    spark = (n_fn > 0.90).astype(np.float32) * 0.06
    sr = np.clip(sr - pit + spark, 0.0, 1.0)
    sg = np.clip(sg - pit + spark * 0.9, 0.0, 1.0)
    sb = np.clip(sb - pit + spark * 0.7, 0.0, 1.0)

    simg = Image.fromarray((np.stack([sr, sg, sb], axis=-1) * 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(simg, "RGBA")

    # Vẽ mạch vữa ngang & dọc chạm sâu kèm viền vát sáng bắt nắng (có quấn biên cho tuần hoàn)
    mortar_dark = (74, 46, 23, 215)
    mortar_mid = (118, 78, 42, 145)
    edge_hi = (248, 216, 158, 130)

    for r in range(4):
        y0 = r * row_h
        # Mạch vữa ngang (ở biên trên 0 vẽ cả 0 và S để lọc không bị mờ cạnh)
        for y_line in ([0, S] if r == 0 else [y0]):
            sd.line([(0, y_line), (S, y_line)], fill=mortar_dark, width=6)
            sd.line([(0, y_line + 4), (S, y_line + 4)], fill=edge_hi, width=2)
            if y_line >= 3:
                sd.line([(0, y_line - 3), (S, y_line - 3)], fill=mortar_mid, width=2)

        off = (col_w // 2) if (r % 2 == 1) else 0
        for c in range(2):
            x0 = (c * col_w - off) % S
            xs = [0, S] if x0 == 0 else [x0]
            for xv in xs:
                sd.line([(xv, y0), (xv, y0 + row_h)], fill=mortar_dark, width=6)
                sd.line([(xv + 4, y0 + 5), (xv + 4, y0 + row_h - 4)], fill=edge_hi, width=2)

    # Vết nứt phong hóa mảnh trên một vài phiến đá
    rng_cr = np.random.default_rng(4150)
    for _ in range(10):
        cx = float(rng_cr.uniform(36, S - 36))
        cy = float(rng_cr.uniform(20, S - 20))
        pts = [(cx, cy)]
        ang = float(rng_cr.uniform(-0.35, 0.45))
        for _s in range(4):
            ang += float(rng_cr.uniform(-0.45, 0.45))
            cx += math.cos(ang) * float(rng_cr.uniform(10, 20))
            cy += math.sin(ang) * float(rng_cr.uniform(8, 16))
            pts.append((cx, cy))
        sd.line(pts, fill=(84, 52, 26, 110), width=2)
        sd.line([(px + 1.5, py + 1.5) for px, py in pts], fill=(246, 212, 152, 65), width=1)

    simg = simg.filter(ImageFilter.SMOOTH)
    sandstone_p = os.path.join(HERE, "tex_aqueduct_sandstone.png")
    simg.save(sandstone_p)

    # =========================================================================
    # 2. tex_aqueduct_moss_trim.png (512x512)
    #    - Nửa trên (v_up in [0.50, 1.00]): đá lòng máng thấm ẩm & vệt rêu xanh ngọc bích
    #    - Nửa dưới (v_up in [0.00, 0.50]): đai kẹp đồng cổ (aged bronze) + gỉ xanh + đinh tán
    # =========================================================================
    m_lg = _periodic_noise_2d(S, S, 36, 4201)
    m_md = _periodic_noise_2d(S, S, 12, 4202)
    m_fn = _periodic_noise_2d(S, S, 4, 4203)

    # Tham số nội suy trong nửa trên: 0.0 tại v_up=0.50 (đáy lòng máng ướt nhất) -> 1.0 tại v_up=1.00 (mép trên thành trong)
    t_wall = np.clip((v_up - 0.50) / 0.50, 0.0, 1.0)
    flow_streak = np.sin(u * 14.0 * math.pi + m_lg * 3.8) * 0.5 + 0.5
    moss_clump = 0.46 * m_lg + 0.34 * m_md + 0.20 * m_fn

    # Ngấn mực nước dập dờn quanh t_wall ~ 0.44
    water_edge = 0.44 + 0.08 * np.sin(u * 6.0 * math.pi + m_lg * 2.5) + (m_md - 0.5) * 0.12
    # Độ phủ rêu emerald-teal dày nhất ở vùng ngập nước t_wall < water_edge
    moss_mask = np.clip((water_edge - t_wall) / 0.16 + (moss_clump - 0.45) * 0.85, 0.0, 1.0)
    moss_mask = moss_mask * moss_mask * (3.0 - 2.0 * moss_mask)
    wet_stone = np.clip((water_edge + 0.12 - t_wall) / 0.14, 0.0, 1.0)
    mineral_rim = np.exp(-((t_wall - water_edge) / 0.045) ** 2)

    # Đá sa thạch nền (ẩm tối ở đáy -> khô ấm lên trên)
    base_r = (0.82 - 0.36 * wet_stone) + (m_md - 0.5) * 0.08 + (m_fn - 0.5) * 0.04
    base_g = (0.61 - 0.24 * wet_stone) + (m_md - 0.5) * 0.07 + (m_fn - 0.5) * 0.04
    base_b = (0.36 - 0.14 * wet_stone) + (m_md - 0.5) * 0.05 + (m_fn - 0.5) * 0.03

    # Màu rêu xanh ngọc bích ẩm (emerald-teal) có vệt loang theo dòng chảy u
    moss_r = 0.09 + 0.09 * flow_streak + 0.08 * moss_clump
    moss_g = 0.42 + 0.20 * flow_streak + 0.12 * moss_clump
    moss_b = 0.32 + 0.12 * flow_streak + 0.08 * moss_clump

    top_r = base_r * (1.0 - moss_mask * 0.86) + moss_r * (moss_mask * 0.86) + mineral_rim * 0.12
    top_g = base_g * (1.0 - moss_mask * 0.86) + moss_g * (moss_mask * 0.86) + mineral_rim * 0.12
    top_b = base_b * (1.0 - moss_mask * 0.86) + moss_b * (moss_mask * 0.86) + mineral_rim * 0.09

    # Nửa dưới: đồng cổ rèn (aged hammered bronze + verdigris patina ở biên)
    b_lg = _periodic_noise_2d(S, S, 24, 4301)
    b_fn = _periodic_noise_2d(S, S, 5, 4302)
    t_band = np.clip(v_up / 0.50, 0.0, 1.0)  # 0..1 trong nửa dưới
    edge_dist = np.abs(t_band - 0.5) * 2.0   # 0 giữa đai, 1 ở hai mép đai
    hammer = 0.92 + (b_lg - 0.5) * 0.22 + (b_fn - 0.5) * 0.12 - edge_dist * 0.14
    patina = np.clip((b_lg - 0.54) * 1.8 + edge_dist * 0.28, 0.0, 0.42)

    bot_r = 0.72 * hammer * (1.0 - patina) + 0.24 * patina
    bot_g = 0.50 * hammer * (1.0 - patina) + 0.55 * patina
    bot_b = 0.24 * hammer * (1.0 - patina) + 0.46 * patina

    top_half = v_up >= 0.50
    tarr = np.zeros((S, S, 3), dtype=np.float32)
    tarr[..., 0] = np.where(top_half, top_r, bot_r)
    tarr[..., 1] = np.where(top_half, top_g, bot_g)
    tarr[..., 2] = np.where(top_half, top_b, bot_b)

    timg = Image.fromarray(np.clip(tarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    td = ImageDraw.Draw(timg, "RGBA")

    # Nửa trên giữ liền mạch tự nhiên theo dòng chảy (không vạch kẻ ngang cắt ngang đỉnh rêu)
    # Đường ngăn đôi atlas & viền dập nổi cho đai đồng cổ (nửa dưới: y in [256, 512])
    td.rectangle([0, 254, S, 268], fill=(48, 32, 16, 210))
    td.rectangle([0, 268, S, 274], fill=(226, 178, 102, 130))
    td.rectangle([0, 496, S, S], fill=(48, 32, 16, 210))
    td.rectangle([0, 490, S, 496], fill=(214, 166, 92, 120))

    # Hàng đinh tán đồng rèn dọc chính giữa đai (y = 384 -> v_up = 0.25)
    for rx in range(32, S, 64):
        td.ellipse([rx - 13, 384 - 13, rx + 13, 384 + 13], fill=(42, 28, 14, 215))
        td.ellipse([rx - 10, 384 - 10, rx + 10, 384 + 10], fill=(178, 128, 58, 240))
        td.ellipse([rx - 6, 384 - 7, rx + 4, 384 + 3], fill=(242, 198, 118, 220))

    trim_p = os.path.join(HERE, "tex_aqueduct_moss_trim.png")
    timg.save(trim_p)

    return sandstone_p, trim_p


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(
    name: str,
    img_path: str,
    roughness: float = 0.86,
    tint: tuple[float, float, float, float] = (1.0, 1.0, 1.0, 1.0),
    metallic: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path, check_existing=True)
    if not tx.image.packed_file:
        tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def _clamp_uv(u: float, v: float, vmin: float = 0.01, vmax: float = 0.99) -> tuple[float, float]:
    return (u, max(vmin, min(vmax, v)))


def _assign_stone_box_uv(faces, uv_layer, scale: float = 0.50) -> None:
    """Box-projection UV theo tọa độ thế giới (1.0 tile = 2.0m khớp mạch vữa qua biên module)."""
    for f in faces:
        if not f.is_valid:
            continue
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            w = lp.vert.co
            if az >= ax and az >= ay:
                lp[uv_layer].uv = (w.x * scale + 0.5, w.y * scale + 0.5)
            elif ax >= ay and ax >= az:
                lp[uv_layer].uv = (w.y * scale + 0.5, w.z * scale)
            else:
                lp[uv_layer].uv = (w.x * scale + 0.5, w.z * scale)


def _assign_bronze_uv(faces, uv_layer, inv_xf: Matrix, size: tuple[float, float, float], is_rivet: bool = False) -> None:
    """Chiếu UV vào nửa dưới của tex_aqueduct_moss_trim.png (v_up in [0.05, 0.45])."""
    for f in faces:
        if not f.is_valid:
            continue
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            lco = inv_xf @ lp.vert.co
            if is_rivet:
                # Nút đinh tán chọn vùng giữa quanh hàng đinh (u ~ 32/512 = 0.0625)
                u = 0.0625 + (lco.y + lco.x) * 0.35
                v = 0.25 + lco.z * 0.8
                lp[uv_layer].uv = _clamp_uv(u, v, 0.16, 0.34)
                continue
            # Chọn trục dài nhất làm u chạy dọc đai đồng có hàng đinh ở giữa
            if size[2] >= size[0] and size[2] >= size[1]:
                u = lco.z * 1.4 + 0.5
                t_w = (lco.y / max(0.02, size[1])) + 0.5 if ax >= ay else (lco.x / max(0.02, size[0])) + 0.5
            elif size[1] >= size[0] and size[1] >= size[2]:
                u = lco.y * 1.4 + 0.5
                t_w = (lco.z / max(0.02, size[2])) + 0.5
            else:
                u = lco.x * 1.4 + 0.5
                t_w = (lco.z / max(0.02, size[2])) + 0.5
            if az > 0.7 and size[0] >= size[2] and size[1] >= size[2]:
                t_w = (lco.y / max(0.02, size[1])) + 0.5
            v = 0.06 + max(0.0, min(1.0, t_w)) * 0.38
            lp[uv_layer].uv = _clamp_uv(u, v, 0.05, 0.45)


def add_box(
    bm,
    uv_layer,
    mat_xf: Matrix,
    size: tuple[float, float, float],
    bevel: float = 0.015,
    mat_idx: int = 0,
    uv_kind: str = "stone",
    bevel_y_ends: bool = True,
) -> list:
    """Tạo khối hộp, vát cạnh tùy chọn và gán UV cho toàn bộ mặt sinh ra (kể cả mặt chính sau bevel)."""
    existing_faces = set(bm.faces)
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    local_scale = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.transform(bm, matrix=mat_xf @ local_scale, verts=vs)

    if bevel > 0.0005:
        edges = list({e for v in vs for e in v.link_edges})
        if not bevel_y_ends:
            # Giữ nguyên mép cắt tại y = ±2.00m để nối khít tuyệt đối với đốt kế tiếp
            edges = [
                e for e in edges
                if not (
                    abs(e.verts[0].co.y) > HALF_Y - 0.01
                    and abs(e.verts[1].co.y) > HALF_Y - 0.01
                )
            ]
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")

    all_faces = [f for f in bm.faces if f not in existing_faces and f.is_valid]
    for f in all_faces:
        f.material_index = mat_idx

    bm.normal_update()
    if uv_kind == "stone":
        _assign_stone_box_uv(all_faces, uv_layer, scale=0.50)
    elif uv_kind == "bronze":
        _assign_bronze_uv(all_faces, uv_layer, mat_xf.inverted(), size, is_rivet=False)
    elif uv_kind == "rivet":
        _assign_bronze_uv(all_faces, uv_layer, mat_xf.inverted(), size, is_rivet=True)
    return all_faces


def add_prism_yz_extrude_x(
    bm,
    uv_layer,
    pts_yz: list[tuple[float, float]],
    x0: float,
    x1: float,
    mat_idx: int = 0,
    uv_kind: str = "stone",
) -> list:
    """Tạo khối lăng trụ từ đa giác lồi trong mặt phẳng YZ đùn dọc trục X in [x0, x1]."""
    ring_l = [bm.verts.new((x0, y, z)) for (y, z) in pts_yz]
    ring_r = [bm.verts.new((x1, y, z)) for (y, z) in pts_yz]
    faces = []
    # Hai mặt hông
    f_l = bm.faces.new(list(reversed(ring_l)))
    f_r = bm.faces.new(ring_r)
    faces.extend((f_l, f_r))
    n = len(pts_yz)
    for i in range(n):
        ni = (i + 1) % n
        faces.append(bm.faces.new((ring_l[i], ring_l[ni], ring_r[ni], ring_r[i])))
    for f in faces:
        f.material_index = mat_idx
    bm.normal_update()
    if uv_kind == "stone":
        _assign_stone_box_uv(faces, uv_layer, scale=0.50)
    return faces


def build_piers(bm, uv_layer) -> None:
    """Dựng 2 trụ đế đá sa thạch (y = -1.35m và y = +1.35m, min_z = 0.0m, rộng bệ 2.10m)."""
    for yc in PIER_Y_CENTERS:
        # 1. Đế chân bậc 1 (z = 0.00..0.20m, rộng X = 2.10m -> x in [-1.05, +1.05], Y = 1.12m)
        add_box(
            bm,
            uv_layer,
            Matrix.Translation((0.0, yc, 0.10)),
            (2.10, 1.12, 0.20),
            bevel=0.015,
            mat_idx=0,
        )
        # 2. Đế chân bậc 2 (z = 0.20..0.42m, rộng X = 1.98m -> x in [-0.99, +0.99], Y = 1.00m)
        add_box(
            bm,
            uv_layer,
            Matrix.Translation((0.0, yc, 0.31)),
            (1.98, 1.00, 0.22),
            bevel=0.015,
            mat_idx=0,
        )
        # 3. Thân trụ 3 tầng khối đá xếp chồng (z = 0.42..1.28m, x in [-0.92, +0.92] + bổ trụ góc tới ±0.95m)
        courses = [
            (0.42, 0.70, 1.84, 0.90),
            (0.70, 0.99, 1.82, 0.88),
            (0.99, 1.28, 1.84, 0.90),
        ]
        for z0, z1, wx, wy in courses:
            add_box(
                bm,
                uv_layer,
                Matrix.Translation((0.0, yc, (z0 + z1) * 0.5)),
                (wx, wy, z1 - z0),
                bevel=0.014,
                mat_idx=0,
            )

        # Cặp bổ trụ nổi hai bên sườn X (tăng nét kiến trúc La Mã/Sa Mạc, x đạt ±0.95m)
        for sx in (-1.0, 1.0):
            for sy in (-0.31, 0.31):
                add_box(
                    bm,
                    uv_layer,
                    Matrix.Translation((sx * 0.915, yc + sy, 0.85)),
                    (0.07, 0.22, 0.84),
                    bevel=0.010,
                    mat_idx=0,
                )

        # 4. Cổ trụ & mũ đầu trụ đỡ chân vòm (impost capital: z = 1.28..1.42m)
        add_box(
            bm,
            uv_layer,
            Matrix.Translation((0.0, yc, 1.31)),
            (1.90, 0.94, 0.06),
            bevel=0.010,
            mat_idx=0,
        )
        add_box(
            bm,
            uv_layer,
            Matrix.Translation((0.0, yc, 1.38)),
            (1.96, 1.00, 0.08),
            bevel=0.012,
            mat_idx=0,
        )


def build_arch_and_spandrels(bm, uv_layer) -> None:
    """Dựng vòm đá vát cạnh (z = 1.40..2.50m) + tường chèn spandrel + vai dầm đỡ đầu máng."""
    n_voussoirs = 9
    # Để dây cung đáy khối đá khóa đỉnh nằm đúng tại z = 2.500m
    rise = (ARCH_CROWN_Z - ARCH_SPRING_Z) / math.sin(4.0 * math.pi / n_voussoirs)
    ry_in = ARCH_HALF_SPAN_Y

    in_pts: list[tuple[float, float]] = []
    for k in range(n_voussoirs + 1):
        theta = math.pi * k / n_voussoirs
        y = -ry_in * math.cos(theta)
        z = ARCH_SPRING_Z + rise * math.sin(theta)
        in_pts.append((y, z))

    # 1. Tường chèn spandrel nối từ lưng vòm lên đáy bản sàn máng (z = 2.55m, x in [-0.79, +0.79])
    for i in range(n_voussoirs):
        y0, z0 = in_pts[i]
        y1, z1 = in_pts[i + 1]
        # Đảm bảo đa giác không suy biến nếu sát 2.55m
        top_z = SLAB_BOT_Z
        z0_c = min(z0, top_z - 0.02)
        z1_c = min(z1, top_z - 0.02)
        poly = [(y0, z0_c), (y1, z1_c), (y1, top_z), (y0, top_z)]
        add_prism_yz_extrude_x(bm, uv_layer, poly, -0.79, 0.79, mat_idx=0)

    # 2. Hai vai tường trên đầu trụ (z = 1.42..2.55m, y in [-1.82, -0.88] và [+0.88, +1.82])
    for sgn in (-1.0, 1.0):
        # Khối tường chính phía trên mũ trụ
        add_box(
            bm,
            uv_layer,
            Matrix.Translation((0.0, sgn * 1.34, 1.985)),
            (1.60, 0.94, 1.13),
            bevel=0.015,
            mat_idx=0,
        )
        # Bậc dầm hẫng (corbel) đỡ phần đầu máng vươn tới y = ±2.00m
        add_box(
            bm,
            uv_layer,
            Matrix.Translation((0.0, sgn * 1.88, 2.26)),
            (1.56, 0.24, 0.24),
            bevel=0.012,
            mat_idx=0,
            bevel_y_ends=False,
        )
        add_box(
            bm,
            uv_layer,
            Matrix.Translation((0.0, sgn * 1.90, 2.45)),
            (1.60, 0.20, 0.20),
            bevel=0.012,
            mat_idx=0,
            bevel_y_ends=False,
        )

    # 3. 9 khối đá vòm (voussoirs) nổi mặt tiền & gầm vòm, khóa đỉnh (i=4) vươn cao nổi bật
    for i in range(n_voussoirs):
        is_key = (i == n_voussoirs // 2)
        th0 = math.pi * i / n_voussoirs
        th1 = math.pi * (i + 1) / n_voussoirs
        th_mid = 0.5 * (th0 + th1)

        y0, z0 = in_pts[i]
        y1, z1 = in_pts[i + 1]
        ym = 0.5 * (y0 + y1)
        zm = 0.5 * (z0 + z1)

        tang = Vector((0.0, y1 - y0, z1 - z0))
        seg_len = tang.length
        tang.normalize()
        # Pháp tuyến hướng ra ngoài vòm trong mặt phẳng YZ
        out_n = Vector((0.0, -tang.z, tang.y))

        # Độ dày hướng kính của vòng vòm: bên trong giữ dưới đáy máng, ở hai mặt ngoài nhô khối nổi
        rad_t = 0.28 if is_key else 0.22
        if is_key:
            # Khóa đỉnh giữ đáy tại z=2.50m, phần nhô mặt ngoài (x=±0.86m) cao tới 2.78m không chạm rãnh nước
            for sx in (-1.0, 1.0):
                # Hai mảng khóa đỉnh nổi hai bên thành ngoài (x in [±0.73, ±0.88])
                add_box(
                    bm,
                    uv_layer,
                    Matrix.Translation((sx * 0.805, 0.0, 2.62)),
                    (0.15, seg_len * 0.96, 0.28),
                    bevel=0.014,
                    mat_idx=0,
                )
            # Đáy khóa đỉnh vòm nằm ngang dưới sàn máng (z = 2.49..2.56m)
            add_box(
                bm,
                uv_layer,
                Matrix.Translation((0.0, 0.0, 2.525)),
                (1.66, seg_len * 0.94, 0.06),
                bevel=0.008,
                mat_idx=0,
            )
            continue

        # Khối voussoir thường: đặt xoay theo góc tiếp tuyến vòm
        # Giới hạn cao độ bên trong (|x| <= 0.78) không đè lên sàn máng z=2.55m; vành ngoài (x ~ ±0.84) nổi gờ
        center_pos = Vector((0.0, ym, zm)) + out_n * (rad_t * 0.5 - 0.01)
        # Chỉ giữ phần nhô vượt z=2.55 ở hai mép ngoài nếu ở gần đỉnh (i=3, 5)
        rot_angle = math.atan2(tang.z, tang.y)
        xf_v = Matrix.Translation(center_pos) @ Matrix.Rotation(rot_angle, 4, "X")

        # Kiểm tra đỉnh cao nhất của khối này ở giữa (|x|<=0.76)
        top_est = center_pos.z + abs(out_n.z) * (rad_t * 0.5) + abs(tang.z) * (seg_len * 0.45)
        if top_est <= SLAB_BOT_Z + 0.01:
            vs_faces = add_box(
                bm,
                uv_layer,
                xf_v,
                (1.68, seg_len * 0.95, rad_t),
                bevel=0.012,
                mat_idx=0,
            )
        else:
            # Vòm sát đỉnh (i=3, 5): lõi giữa thấp hơn 2.56m, còn hai vành ngoài x=±0.805 nổi đầy đủ độ dày
            xf_core = Matrix.Translation(Vector((0.0, ym, zm)) + out_n * 0.05) @ Matrix.Rotation(rot_angle, 4, "X")
            add_box(
                bm,
                uv_layer,
                xf_core,
                (1.56, seg_len * 0.94, 0.12),
                bevel=0.010,
                mat_idx=0,
            )
            for sx in (-1.0, 1.0):
                xf_side = Matrix.Translation(Vector((sx * 0.80, ym, zm)) + out_n * (rad_t * 0.5 - 0.01)) @ Matrix.Rotation(
                    rot_angle, 4, "X"
                )
                add_box(
                    bm,
                    uv_layer,
                    xf_side,
                    (0.14, seg_len * 0.95, rad_t),
                    bevel=0.012,
                    mat_idx=0,
                )


def _add_moss_lined_bed(bm, uv_layer) -> None:
    """
    Tạo bản sàn đáy máng nước (z = 2.55..2.80m, x in [-0.80, +0.80], y in [-2.00, +2.00]):
    - Mặt đáy lòng rãnh (z = 2.800m, x in [-0.50, +0.50]) dùng mat_idx=1 (rêu ẩm xanh ngọc bích).
    - Các mặt ngoài & đáy dưới dùng mat_idx=0 (đá sa thạch).
    """
    # Chia 4 đoạn theo Y để lưới sạch & dễ chia rêu
    y_stops = [-2.0, -1.0, 0.0, 1.0, 2.0]
    x_stops = [-0.80, -0.50, 0.0, 0.50, 0.80]
    z0, z1 = SLAB_BOT_Z, BED_Z

    # Tạo lưới đỉnh trên và dưới
    top_grid = []
    bot_grid = []
    for y in y_stops:
        trow, brow = [], []
        for x in x_stops:
            trow.append(bm.verts.new((x, y, z1)))
            brow.append(bm.verts.new((x, y, z0)))
        top_grid.append(trow)
        bot_grid.append(brow)

    ny = len(y_stops) - 1
    nx = len(x_stops) - 1

    # Mặt trên (z = 2.80m) & mặt dưới (z = 2.55m)
    for j in range(ny):
        for i in range(nx):
            f_top = bm.faces.new((top_grid[j][i], top_grid[j][i + 1], top_grid[j + 1][i + 1], top_grid[j + 1][i]))
            f_bot = bm.faces.new((bot_grid[j][i], bot_grid[j + 1][i], bot_grid[j + 1][i + 1], bot_grid[j][i + 1]))
            f_bot.material_index = 0
            # Hai ô giữa (i = 1, 2 -> x in [-0.50, +0.50]) là lòng máng nước rêu ẩm!
            if i in (1, 2):
                f_top.material_index = 1
                for lp in f_top.loops:
                    co = lp.vert.co
                    t_across = (co.x + INNER_HALF_W) / (2.0 * INNER_HALF_W)
                    u = co.y * 0.50 + 0.5 + 0.18 * t_across
                    # Tập trung rêu xanh ngọc đậm ở chân hai vách và rải vệt ẩm dọc lòng máng
                    v = 0.53 + 0.085 * math.sin(t_across * math.pi)
                    lp[uv_layer].uv = _clamp_uv(u, v, 0.52, 0.63)
            else:
                f_top.material_index = 0
                _assign_stone_box_uv([f_top], uv_layer, scale=0.50)
            _assign_stone_box_uv([f_bot], uv_layer, scale=0.50)

    # Hai thành bên bản sàn (x = -0.80 và x = +0.80)
    side_faces = []
    for j in range(ny):
        f_l = bm.faces.new((bot_grid[j][0], top_grid[j][0], top_grid[j + 1][0], bot_grid[j + 1][0]))
        f_r = bm.faces.new((bot_grid[j][-1], bot_grid[j + 1][-1], top_grid[j + 1][-1], top_grid[j][-1]))
        side_faces.extend((f_l, f_r))
    # Hai đầu y = -2.00 và y = +2.00
    for i in range(nx):
        f_b = bm.faces.new((bot_grid[0][i], bot_grid[0][i + 1], top_grid[0][i + 1], top_grid[0][i]))
        f_f = bm.faces.new((bot_grid[-1][i], top_grid[-1][i], top_grid[-1][i + 1], bot_grid[-1][i + 1]))
        side_faces.extend((f_b, f_f))

    for f in side_faces:
        f.material_index = 0
    bm.normal_update()
    _assign_stone_box_uv(side_faces, uv_layer, scale=0.50)


def _add_moss_trough_wall(bm, uv_layer, side_sign: float) -> None:
    """
    Dựng 1 thành máng dọc y in [-2.00, +2.00], cao z = 2.80..3.50m:
    - Mặt trong (|x| = 0.50m) dùng mat_idx=1 với v_up chuyển từ rêu ướt (0.54) lên đá ẩm (0.97).
    - Mặt ngoài (|x| = 0.80m) chia 4 phiến đá có rãnh mạch nhẹ, dùng mat_idx=0.
    """
    x_in = side_sign * INNER_HALF_W
    x_out = side_sign * OUTER_HALF_W
    x_lo, x_hi = min(x_in, x_out), max(x_in, x_out)

    # 4 đoạn theo Y khớp liền mạch tại y = ±2.00
    y_stops = [-2.0, -1.0, 0.0, 1.0, 2.0]
    z_stops = [BED_Z, 3.15, WALL_TOP_Z]

    for j in range(4):
        y0, y1 = y_stops[j], y_stops[j + 1]
        # Tạo khối tường cho đoạn [y0, y1] với z chia làm 2 tầng khối đá
        for k in range(2):
            za, zb = z_stops[k], z_stops[k + 1]
            v000 = bm.verts.new((x_lo, y0, za))
            v100 = bm.verts.new((x_hi, y0, za))
            v110 = bm.verts.new((x_hi, y1, za))
            v010 = bm.verts.new((x_lo, y1, za))
            v001 = bm.verts.new((x_lo, y0, zb))
            v101 = bm.verts.new((x_hi, y0, zb))
            v111 = bm.verts.new((x_hi, y1, zb))
            v011 = bm.verts.new((x_lo, y1, zb))

            f_bot = bm.faces.new((v000, v010, v110, v100))
            f_top = bm.faces.new((v001, v101, v111, v011))
            f_y0 = bm.faces.new((v000, v100, v101, v001))
            f_y1 = bm.faces.new((v010, v011, v111, v110))
            f_xm = bm.faces.new((v000, v001, v011, v010))   # x = x_lo
            f_xp = bm.faces.new((v100, v110, v111, v101))   # x = x_hi

            inner_f = f_xp if side_sign < 0 else f_xm
            outer_f = f_xm if side_sign < 0 else f_xp

            for f in (f_bot, f_top, f_y0, f_y1, outer_f):
                f.material_index = 0
            bm.normal_update()
            _assign_stone_box_uv((f_bot, f_top, f_y0, f_y1, outer_f), uv_layer, scale=0.50)

            inner_f.material_index = 1
            for lp in inner_f.loops:
                co = lp.vert.co
                u = co.y * 0.50 + 0.5
                tz = max(0.0, min(1.0, (co.z - BED_Z) / (WALL_TOP_Z - BED_Z)))
                v = 0.53 + tz * 0.44
                lp[uv_layer].uv = _clamp_uv(u, v, 0.52, 0.98)

        # Chỉ khắc gờ mạch đá nhỏ nổi ở mặt ngoài giữa mỗi đoạn (tránh cắt tại y=±2.00)
        if j < 3:
            seam_y = y1
            add_box(
                bm,
                uv_layer,
                Matrix.Translation((side_sign * 0.808, seam_y, 3.15)),
                (0.018, 0.04, 0.66),
                bevel=0.004,
                mat_idx=0,
            )


def build_trough_and_coping(bm, uv_layer) -> None:
    """Dựng toàn bộ máng nước z = 2.55..3.60m đúng kích thước seam dùng chung."""
    # 1. Bản sàn đáy máng z = 2.55..2.80m (mặt trên rêu ẩm tại z = 2.80m)
    _add_moss_lined_bed(bm, uv_layer)

    # 2. Hai thành máng z = 2.80..3.50m (mặt trong |x|=0.50m, mặt ngoài |x|=0.80m)
    _add_moss_trough_wall(bm, uv_layer, -1.0)
    _add_moss_trough_wall(bm, uv_layer, 1.0)

    # 3. Mũ đá coping cap (z = 3.50..3.60m, x in [-0.90, -0.50] và [+0.50, +0.90])
    #    Chia làm 4 phiến coping mỗi bên để mạch vữa rõ nét, đầu cuối phẳng tại y = ±2.00m
    y_stops = [-2.0, -1.0, 0.0, 1.0, 2.0]
    for sx in (-1.0, 1.0):
        xc = sx * 0.70  # giữa 0.50 và 0.90 -> rộng 0.40m
        for j in range(4):
            y0, y1 = y_stops[j], y_stops[j + 1]
            yc = 0.5 * (y0 + y1)
            seg_y = (y1 - y0) - (0.012 if j < 3 else 0.0) - (0.012 if j > 0 else 0.0)
            # Giữ đầu j=0 chạm đúng y=-2.00 và j=3 chạm đúng y=+2.00
            if j == 0:
                y_start, y_end = -2.00, -1.008
            elif j == 3:
                y_start, y_end = 1.008, 2.00
            else:
                y_start, y_end = y0 + 0.008, y1 - 0.008
            yc = 0.5 * (y_start + y_end)
            seg_y = y_end - y_start
            add_box(
                bm,
                uv_layer,
                Matrix.Translation((xc, yc, 3.55)),
                (0.40, seg_y, 0.10),
                bevel=0.012,
                mat_idx=0,
                bevel_y_ends=False,
            )

    # Lõi mũ đá liên tục mảnh bên dưới khe coping (tránh hở sáng giữa các phiến coping)
    for sx in (-1.0, 1.0):
        add_box(
            bm,
            uv_layer,
            Matrix.Translation((sx * 0.69, 0.0, 3.53)),
            (0.36, LEN_Y, 0.055),
            bevel=0.0,
            mat_idx=0,
            bevel_y_ends=False,
        )


def build_bronze_reinforcements(bm, uv_layer) -> None:
    """Dựng đai kẹp, thanh giằng ngang & giá đỡ góc bằng đồng cổ trên mặt ngoài máng nước."""
    strap_ys = (-1.66, -0.82, 0.82, 1.66)

    for sx in (-1.0, 1.0):
        # 1. Bốn đai đồng đứng ôm thành ngoài máng (z = 2.52..3.51m) & ke đỡ gờ coping
        for sy in strap_ys:
            # Thanh đai đứng chính ôm sát mặt ngoài thành máng (x = ±0.80m -> ±0.836m)
            add_box(
                bm,
                uv_layer,
                Matrix.Translation((sx * 0.818, sy, 3.015)),
                (0.044, 0.095, 0.99),
                bevel=0.006,
                mat_idx=2,
                uv_kind="bronze",
            )
            # Giá đỡ góc chữ L nâng phần mũ đá coping nhô ra (x = ±0.80..±0.89m, z = 3.41..3.51m)
            add_box(
                bm,
                uv_layer,
                Matrix.Translation((sx * 0.848, sy, 3.46)),
                (0.092, 0.115, 0.088),
                bevel=0.006,
                mat_idx=2,
                uv_kind="bronze",
            )
            # Chân ke tam giác vát xiên dưới mũ coping (z = 3.30..3.42m)
            xf_gusset = (
                Matrix.Translation((sx * 0.832, sy, 3.36))
                @ Matrix.Rotation(sx * -0.58, 4, "Y")
            )
            add_box(
                bm,
                uv_layer,
                xf_gusset,
                (0.048, 0.078, 0.16),
                bevel=0.005,
                mat_idx=2,
                uv_kind="bronze",
            )
            # Chân kẹp dưới đáy sàn máng & thanh chống chéo vào spandrel (z = 2.38..2.56m)
            add_box(
                bm,
                uv_layer,
                Matrix.Translation((sx * 0.822, sy, 2.54)),
                (0.068, 0.12, 0.075),
                bevel=0.006,
                mat_idx=2,
                uv_kind="bronze",
            )
            xf_knee = (
                Matrix.Translation((sx * 0.822, sy, 2.43))
                @ Matrix.Rotation(sx * 0.55, 4, "Y")
            )
            add_box(
                bm,
                uv_layer,
                xf_knee,
                (0.052, 0.082, 0.18),
                bevel=0.005,
                mat_idx=2,
                uv_kind="bronze",
            )

            # Đinh tán đồng rèn nổi trên đai đứng (2 vị trí mỗi đai)
            for rz in (2.76, 3.24):
                add_box(
                    bm,
                    uv_layer,
                    Matrix.Translation((sx * 0.842, sy, rz)),
                    (0.022, 0.036, 0.036),
                    bevel=0.004,
                    mat_idx=2,
                    uv_kind="rivet",
                )

        # 2. Thanh giằng đồng ngang chạy dọc hai bên thân máng nối các đai kẹp (giữa & hai cánh)
        for band_y, band_len in ((-1.24, 0.80), (0.0, 1.60), (1.24, 0.80)):
            add_box(
                bm,
                uv_layer,
                Matrix.Translation((sx * 0.812, band_y, 3.06)),
                (0.032, band_len, 0.068),
                bevel=0.005,
                mat_idx=2,
                uv_kind="bronze",
            )
        # Hai đầu móc neo đồng gần mép y = ±1.82m
        for sy_end in (-1.82, 1.82):
            add_box(
                bm,
                uv_layer,
                Matrix.Translation((sx * 0.812, sy_end, 3.06)),
                (0.032, 0.24, 0.068),
                bevel=0.005,
                mat_idx=2,
                uv_kind="bronze",
            )
            add_box(
                bm,
                uv_layer,
                Matrix.Translation((sx * 0.830, sy_end, 3.06)),
                (0.024, 0.042, 0.042),
                bevel=0.004,
                mat_idx=2,
                uv_kind="rivet",
            )


def build_model() -> None:
    if HAS_PIL:
        sandstone_p, trim_p = generate_textures()
    else:
        subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
        sandstone_p = os.path.join(HERE, "tex_aqueduct_sandstone.png")
        trim_p = os.path.join(HERE, "tex_aqueduct_moss_trim.png")

    clear_scene()
    col = bpy.context.scene.collection

    mat_stone = make_mat(
        "mat_aqueduct_sandstone",
        sandstone_p,
        roughness=0.88,
        tint=(0.82, 0.62, 0.38, 1.0),
        metallic=0.0,
    )
    mat_moss = make_mat(
        "mat_aqueduct_moss",
        trim_p,
        roughness=0.62,
        tint=(0.24, 0.58, 0.46, 1.0),
        metallic=0.0,
    )
    mat_bronze = make_mat(
        "mat_aqueduct_bronze",
        trim_p,
        roughness=0.42,
        tint=(0.68, 0.48, 0.24, 1.0),
        metallic=0.72,
    )

    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()

    build_piers(bm, uv)
    build_arch_and_spandrels(bm, uv)
    build_trough_and_coping(bm, uv)
    build_bronze_reinforcements(bm, uv)

    # Kẹp chặt min_z về đúng 0.000m (tránh sai lệch nhỏ do bevel góc đế dưới)
    bm.verts.ensure_lookup_table()
    min_z = min(v.co.z for v in bm.verts)
    if abs(min_z) > 1e-6:
        for v in bm.verts:
            v.co.z -= min_z

    # Blender 5.2 flat shading rule: f.smooth = False & poly.use_smooth = False, không dùng use_auto_smooth
    bm.normal_update()
    for f in bm.faces:
        f.smooth = False

    mesh = bpy.data.meshes.new("AqueductPillarStraight_mesh")
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = False

    mesh.materials.append(mat_stone)
    mesh.materials.append(mat_moss)
    mesh.materials.append(mat_bronze)

    obj = bpy.data.objects.new("AqueductPillarStraight", mesh)
    col.objects.link(obj)

    blend_path = os.path.join(HERE, "aqueduct_pillar_straight.blend")
    glb_path = os.path.join(HERE, "aqueduct_pillar_straight.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print("DONE aqueduct_pillar_straight ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
