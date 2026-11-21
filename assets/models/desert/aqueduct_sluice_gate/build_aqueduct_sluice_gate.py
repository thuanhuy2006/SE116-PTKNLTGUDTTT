"""
Tạo asset 3D: Aqueduct Sluice Gate (Cửa Đập Xích Máng Nước - Shoot-to-break-chain puzzle)
Thư mục nguồn: assets/models/desert/aqueduct_sluice_gate/
Đầu ra:
  - tex_aqueduct_stone.png (512x512 đá sa thạch chạm khắc + vệt rêu ẩm dòng chảy quanh lòng máng)
  - tex_sluice_wood_bronze.png (512x512 nửa trên: ván gỗ sồi/tuyết tùng nẹp đai; nửa dưới: đồng cổ rèn cho khung/xích/tời)
  - tex_chain_target.png (512x512 bia khóa huy hiệu đỏ thẫm - hổ phách - vàng rực cho Súng nhắm bắn)
  - aqueduct_sluice_gate.blend, aqueduct_sluice_gate.glb

Cấu trúc sub-object trong .glb:
  - SluiceGateFrame : 2 trụ đá sa thạch bậc thang, vòm đỡ dưới máng, đoạn máng chữ U chuẩn seam, xà ngang & trống tời đồng
  - SluiceBlade     : Cửa gỗ sồi nẹp đai đồng (x in [-0.54, +0.54], z in [2.80, 3.65]) + 2 dây xích thô nối lên trống tời
  - ChainLockTarget : Huy hiệu ổ khóa viền đồng đỏ-vàng nổi bật ở mặt trước (+Y, y=+0.55..+0.85, z=3.65)

Quy ước chuẩn:
  - min_z = 0.0 Blender (min_height_godot = 0.0)
  - Mặt trước hướng +Y Blender (-Z Godot sau export_yup=True)
  - Kích thước tổng: ~3.20m (X) x ~4.60m (Z cao Blender / Y Godot) x ~2.80m (Y sâu Blender / Z Godot)
  - Seam máng nước chung (khớp thẳng/góc): y in [-1.40, +1.40], đáy máng z=2.80 (bản đáy 2.55..2.80),
    lòng trong rộng 1.00m (x in [-0.50, +0.50]), phủ bì rộng 1.60m (x in [-0.80, +0.80]), thành cao z=3.50.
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

# Kích thước seam chuẩn của máng dẫn nước (Blender coords)
TROUGH_Y_HALF = 1.40
TROUGH_INNER_HALF = 0.50
TROUGH_OUTER_HALF = 0.80
TROUGH_SLAB_BOT = 2.55
TROUGH_FLOOR_Z = 2.80
TROUGH_WALL_TOP = 3.50
SLUICE_SLOT_Y0 = 0.16
SLUICE_SLOT_Y1 = 0.36
SLUICE_Y_CENTER = 0.5 * (SLUICE_SLOT_Y0 + SLUICE_SLOT_Y1)  # +0.26m


def _noise_grid(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def generate_textures() -> tuple[str, str, str]:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")

    S = 512
    u = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]
    v_down = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]
    v_up = 1.0 - v_down  # Blender UV v: 0 ở đáy ảnh, 1 ở đỉnh ảnh

    # -------------------------------------------------------------------------
    # 1. tex_aqueduct_stone.png (512x512)
    #    - v_up in [0.36, 1.00]: khối đá sa thạch chạm khắc vàng ấm + mạch vữa + vết nứt
    #    - v_up in [0.00, 0.36]: dải đá thấm ẩm sẫm + vệt rêu xanh dọc vùng lòng máng
    # -------------------------------------------------------------------------
    n_lg = _noise_grid(S, S, 28, 301)
    n_md = _noise_grid(S, S, 10, 302)
    n_fn = _noise_grid(S, S, 4, 303)

    sarr = np.zeros((S, S, 3), dtype=np.float32)
    sarr[..., 0] = 0.80 + (n_lg - 0.5) * 0.12 + (n_md - 0.5) * 0.06 + (n_fn - 0.5) * 0.03
    sarr[..., 1] = 0.60 + (n_lg - 0.5) * 0.10 + (n_md - 0.5) * 0.05 + (n_fn - 0.5) * 0.03
    sarr[..., 2] = 0.36 + (n_lg - 0.5) * 0.08 + (n_md - 0.5) * 0.04 + (n_fn - 0.5) * 0.02

    # Vệt ẩm nước & rêu xanh bám dọc phần đáy ảnh (v_up < 0.35) cho lòng máng dẫn nước
    water_edge = 0.28 + 0.045 * np.sin(u * 6.0 * math.pi + n_lg * 2.4) + (n_md - 0.5) * 0.05
    wet_mask = np.clip((water_edge - v_up) / 0.10, 0.0, 1.0)
    wet_mask = wet_mask * wet_mask * (3.0 - 2.0 * wet_mask)

    moss_streak = (
        np.sin(u * 26.0 * math.pi + n_lg * 3.8) * 0.5 + 0.5
    ) * 0.55 + n_md * 0.45
    moss_height = np.clip((0.23 - v_up + (n_lg - 0.5) * 0.09) / 0.11, 0.0, 1.0)
    moss_mask = np.clip((moss_streak - 0.40) / 0.38, 0.0, 1.0) * moss_height

    # Tối ẩm khoáng nước
    sarr[..., 0] *= 1.0 - wet_mask * 0.40
    sarr[..., 1] *= 1.0 - wet_mask * 0.34
    sarr[..., 2] *= 1.0 - wet_mask * 0.36
    # Phủ rêu xanh ô-liu ẩm bám khe đá
    sarr[..., 0] = sarr[..., 0] * (1.0 - moss_mask * 0.65) + 0.20 * (moss_mask * 0.65)
    sarr[..., 1] = sarr[..., 1] * (1.0 - moss_mask * 0.55) + 0.44 * (moss_mask * 0.55)
    sarr[..., 2] = sarr[..., 2] * (1.0 - moss_mask * 0.68) + 0.15 * (moss_mask * 0.68)

    simg = Image.fromarray(np.clip(sarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(simg, "RGBA")

    # Lát 4 hàng khối đá sa thạch so le (trên khô, dưới ẩm)
    rows = [0, 118, 238, 360, 512]
    offsets = [0, 88, 36, 130]
    for ri in range(len(rows) - 1):
        y0, y1 = rows[ri], rows[ri + 1]
        step_x = 170 if ri % 2 == 0 else 192
        is_wet_row = ri >= 3
        for x0 in range(-offsets[ri], S + step_x, step_x):
            bx0, bx1 = x0, x0 + step_x
            shade = ((ri * 31 + x0 * 17) % 22) - 11
            tint_alpha = 32 if is_wet_row else 44
            sd.rectangle(
                [bx0 + 6, y0 + 6, bx1 - 6, y1 - 6],
                fill=(max(0, min(255, 198 + shade)), max(0, min(255, 150 + shade)), max(0, min(255, 96 + shade // 2)), tint_alpha),
            )
            hi_alpha = 95 if is_wet_row else 160
            sd.line([(bx0 + 5, y0 + 5), (bx1 - 6, y0 + 5)], fill=(244, 212, 160, hi_alpha), width=3)
            sd.line([(bx0 + 5, y0 + 5), (bx0 + 5, y1 - 6)], fill=(232, 196, 140, hi_alpha - 25), width=2)
            sd.line([(bx0 + 5, y1 - 5), (bx1 - 5, y1 - 5)], fill=(86, 56, 32, 155), width=3)
            sd.line([(bx1 - 5, y0 + 5), (bx1 - 5, y1 - 5)], fill=(96, 62, 36, 120), width=2)
            sd.rectangle([bx0, y0, bx1, y0 + 3], fill=(68, 44, 24, 200))
            sd.rectangle([bx0, y0, bx0 + 3, y1], fill=(68, 44, 24, 200))

    # Đường rãnh chạm khắc nhẹ ở phần trên (v_up ~ 0.90) cho gờ mũ trụ & xà ngang
    sd.rectangle([0, 32, S, 64], fill=(124, 82, 42, 72))
    for gx in range(10, S, 32):
        sd.rectangle([gx, 38, gx + 18, 58], outline=(82, 52, 26, 175), width=2)
        sd.line([(gx + 9, 40), (gx + 9, 56)], fill=(236, 198, 134, 135), width=2)

    # Vết rạn phong hóa nhẹ
    for pts in (
        [(74, 82), (92, 108), (86, 132)],
        [(316, 148), (332, 182), (350, 208)],
        [(182, 258), (198, 294), (188, 322)],
        [(412, 382), (398, 424), (416, 464)],
    ):
        sd.line(pts, fill=(68, 42, 22, 150), width=2)

    simg = simg.filter(ImageFilter.SMOOTH)
    stone_p = os.path.join(HERE, "tex_aqueduct_stone.png")
    simg.save(stone_p)

    # -------------------------------------------------------------------------
    # 2. tex_sluice_wood_bronze.png (512x512)
    #    - Nửa trên (v_up in [0.50, 1.00]): ván gỗ sồi/tuyết tùng nặng ghép nẹp + chân hơi ẩm nước
    #    - Nửa dưới (v_up in [0.00, 0.50]): đồng cổ rèn (aged bronze) + đinh tán & rỉ đồng nhẹ
    # -------------------------------------------------------------------------
    wn1 = _noise_grid(S, S, 24, 311)
    wn2 = _noise_grid(S, S, 5, 312)
    grain = np.sin(u * 40.0 * math.pi + wn1 * 5.0 + np.sin(v_up * 6.0) * 0.7) * 0.5 + 0.5
    plank_id = np.floor(u * 4.0).astype(np.int32) % 4
    plank_tone = np.array([1.03, 0.93, 1.05, 0.90], dtype=np.float32)[plank_id]

    wood_r = (0.66 + grain * 0.14 + (wn2 - 0.5) * 0.06) * plank_tone
    wood_g = (0.43 + grain * 0.10 + (wn2 - 0.5) * 0.05) * plank_tone
    wood_b = (0.22 + grain * 0.06 + (wn2 - 0.5) * 0.04) * plank_tone

    # Dải ẩm nhẹ ở mép dưới gỗ (v_up in [0.50, 0.60])
    wood_wet = np.clip((0.61 - v_up) / 0.08, 0.0, 1.0) * (v_up >= 0.50)
    wood_r *= 1.0 - wood_wet * 0.30
    wood_g *= 1.0 - wood_wet * 0.26
    wood_b *= 1.0 - wood_wet * 0.22

    bn1 = _noise_grid(S, S, 18, 321)
    bn2 = _noise_grid(S, S, 4, 322)
    hammer = np.clip(0.96 + (bn1 - 0.5) * 0.22 + (bn2 - 0.5) * 0.14, 0.68, 1.24)
    patina = np.clip((bn1 - 0.58) * 2.2, 0.0, 0.25)
    bronze_r = 0.76 * hammer * (1.0 - patina) + 0.28 * patina
    bronze_g = 0.53 * hammer * (1.0 - patina) + 0.52 * patina
    bronze_b = 0.24 * hammer * (1.0 - patina) + 0.42 * patina

    top_half = v_up >= 0.50
    wbarr = np.zeros((S, S, 3), dtype=np.float32)
    wbarr[..., 0] = np.where(top_half, wood_r, bronze_r)
    wbarr[..., 1] = np.where(top_half, wood_g, bronze_g)
    wbarr[..., 2] = np.where(top_half, wood_b, bronze_b)

    wbimg = Image.fromarray(np.clip(wbarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    wbd = ImageDraw.Draw(wbimg, "RGBA")
    # Khe ván & đường sáng ván gỗ (nửa trên: y in [0, 256])
    for px in (128, 256, 384):
        wbd.line([(px, 0), (px, 255)], fill=(42, 22, 10, 220), width=5)
        wbd.line([(px + 5, 0), (px + 5, 255)], fill=(208, 148, 90, 120), width=2)
    wbd.line([(0, 0), (0, 255)], fill=(42, 22, 10, 180), width=3)
    for nx in (32, 96, 160, 224, 288, 352, 416, 480):
        for ny in (28, 228):
            wbd.ellipse([nx - 5, ny - 5, nx + 5, ny + 5], fill=(42, 26, 14, 215))

    # Viền mép ranh giữa gỗ & đồng + đinh tán đồng ở dải giữa (y ~ 384)
    wbd.rectangle([0, 255, S, 268], fill=(56, 36, 18, 210))
    wbd.rectangle([0, 268, S, 276], fill=(224, 172, 86, 160))
    wbd.rectangle([0, 496, S, S], fill=(56, 36, 18, 210))
    for rx in range(48, S, 96):
        wbd.ellipse([rx - 10, 384 - 10, rx + 10, 384 + 10], fill=(48, 30, 16, 220))
        wbd.ellipse([rx - 6, 384 - 6, rx + 6, 384 + 6], fill=(228, 172, 88, 245))

    wb_p = os.path.join(HERE, "tex_sluice_wood_bronze.png")
    wbimg.save(wb_p)

    # -------------------------------------------------------------------------
    # 3. tex_chain_target.png (512x512)
    #    Huy hiệu bia khóa đỏ thẫm - hổ phách - vàng rực cho Súng nhắm bắn
    # -------------------------------------------------------------------------
    timg = Image.new("RGB", (S, S), (58, 36, 18))
    td = ImageDraw.Draw(timg, "RGBA")
    cx, cy = S // 2, S // 2

    # Vành đồng sẫm & viền vàng cổ ngoài cùng
    td.ellipse([8, 8, S - 8, S - 8], fill=(64, 40, 20), outline=(228, 174, 70), width=10)
    # Vành đỏ thẫm (Crimson outer lock ring)
    td.ellipse([28, 28, S - 28, S - 28], fill=(182, 28, 24), outline=(92, 18, 14), width=8)
    td.ellipse([40, 40, S - 40, S - 40], outline=(232, 68, 42), width=6)

    # 12 răng khóa vàng-đồng tỏa quanh vành đỏ thẫm
    for deg in range(0, 360, 30):
        ang = math.radians(deg)
        p1 = (cx + math.cos(ang) * 156, cy + math.sin(ang) * 156)
        p2 = (cx + math.cos(ang) * 222, cy + math.sin(ang) * 222)
        td.line([p1, p2], fill=(62, 34, 14), width=14)
        td.line([p1, p2], fill=(248, 184, 52), width=8)

    # Vành ngăn đồng tối
    td.ellipse([86, 86, S - 86, S - 86], fill=(246, 166, 32), outline=(64, 34, 16), width=10)
    # Vòng hổ phách rực (Amber ring)
    td.ellipse([104, 104, S - 104, S - 104], fill=(252, 182, 46), outline=(255, 224, 118), width=5)

    # Tâm rực đỏ-hổ phách-vàng tỏa sáng
    td.ellipse([138, 138, S - 138, S - 138], fill=(214, 42, 22), outline=(88, 24, 14), width=7)
    td.ellipse([166, 166, S - 166, S - 166], fill=(252, 148, 26), outline=(255, 212, 88), width=5)
    td.ellipse([194, 194, S - 194, S - 194], fill=(255, 226, 110), outline=(255, 246, 180), width=4)

    # Biểu tượng lỗ khóa cổ sắc nét ở chính giữa tâm (silhouette đen-đồng viền vàng)
    td.ellipse([cx - 26, cy - 36, cx + 26, cy + 16], fill=(62, 22, 14), outline=(255, 214, 92), width=4)
    td.polygon(
        [(cx - 14, cy + 4), (cx + 14, cy + 4), (cx + 22, cy + 48), (cx - 22, cy + 48)],
        fill=(62, 22, 14),
        outline=(255, 214, 92),
    )

    # Thêm nhiễu rèn nhẹ để hợp chất liệu game
    tn = _noise_grid(S, S, 6, 331)
    tarr = np.asarray(timg, dtype=np.float32) * (0.94 + (tn[..., None] - 0.5) * 0.12)
    target_p = os.path.join(HERE, "tex_chain_target.png")
    Image.fromarray(np.clip(tarr, 0, 255).astype(np.uint8), mode="RGB").save(target_p)

    return stone_p, wb_p, target_p


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(
    name: str,
    img_path: str,
    roughness: float = 0.86,
    metallic: float = 0.0,
    tint: tuple[float, float, float, float] = (1.0, 1.0, 1.0, 1.0),
    emit_strength: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    if not mat.use_nodes:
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
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.28
    if emit_strength > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tx.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def _clamp_uv(u: float, v: float, vmin: float = 0.02, vmax: float = 0.98) -> tuple[float, float]:
    return (u, max(vmin, min(vmax, v)))


def _collect_box_faces_after_bevel(vs: list, bev: dict | None, mat_idx: int) -> list:
    faces = list({f for v in vs if v.is_valid for f in v.link_faces})
    if bev:
        for v in bev.get("verts", []):
            if v.is_valid:
                faces.extend(v.link_faces)
        faces.extend(bev.get("faces", []))
    unique_faces = list({f for f in faces if f.is_valid})
    for f in unique_faces:
        f.material_index = mat_idx
    return unique_faces


def add_box(
    bm,
    uv_layer,
    mat_xf: Matrix,
    size: tuple[float, float, float],
    bevel: float = 0.015,
    mat_idx: int = 0,
    uv_mode: str = "stone_dry",
) -> None:
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    local_scale = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.transform(bm, matrix=mat_xf @ local_scale, verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx
    bev = None
    if bevel > 0.0005:
        edges = list({e for v in vs for e in v.link_edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)

    bm.normal_update()
    inv_xf = mat_xf.inverted()
    all_faces = _collect_box_faces_after_bevel(vs, bev, mat_idx)
    for f in all_faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            w = lp.vert.co
            lco = inv_xf @ w
            if uv_mode == "stone_trough_floor":
                # Mặt đáy lòng máng (z ~ 2.80) ẩm rêu nước; mặt dưới bản đáy (z ~ 2.55) đá ẩm nhẹ
                if n.z > 0.5:
                    lp[uv_layer].uv = _clamp_uv(w.y * 0.45 + 0.5, 0.04 + (w.x / 1.60 + 0.5) * 0.16, 0.03, 0.22)
                elif n.z < -0.5:
                    lp[uv_layer].uv = _clamp_uv(w.x * 0.45 + 0.5, 0.26 + w.y * 0.06, 0.20, 0.38)
                else:
                    u_v = (w.y * 0.42 + 0.5) if ax >= ay else (w.x * 0.42 + 0.5)
                    v_v = 0.24 + ((w.z - TROUGH_SLAB_BOT) / 0.25) * 0.22
                    lp[uv_layer].uv = _clamp_uv(u_v, v_v, 0.22, 0.52)
            elif uv_mode == "stone_trough_wall":
                # Thành trong lòng máng có dải rêu ẩm ở chân (z=2.80 -> v=0.06) chuyển lên đá khô ở mép trên (z=3.50 -> v=0.52)
                if az >= ax and az >= ay:
                    lp[uv_layer].uv = _clamp_uv(w.x * 0.5 + 0.5, 0.45 + w.y * 0.16, 0.36, 0.88)
                elif ax >= ay and ax >= az:
                    is_inner = (w.x * n.x) < 0.0
                    u_v = w.y * 0.45 + 0.5
                    t_z = max(0.0, min(1.0, (w.z - TROUGH_FLOOR_Z) / (TROUGH_WALL_TOP - TROUGH_FLOOR_Z)))
                    if is_inner:
                        lp[uv_layer].uv = _clamp_uv(u_v, 0.06 + t_z * 0.48, 0.04, 0.60)
                    else:
                        lp[uv_layer].uv = _clamp_uv(u_v, 0.38 + t_z * 0.44, 0.36, 0.88)
                else:
                    t_z = max(0.0, min(1.0, (w.z - TROUGH_FLOOR_Z) / (TROUGH_WALL_TOP - TROUGH_FLOOR_Z)))
                    u_v = w.x * 0.45 + 0.5
                    lp[uv_layer].uv = _clamp_uv(u_v, 0.24 + t_z * 0.36, 0.18, 0.68)
            elif uv_mode == "stone_trim":
                # Lấy dải hoa văn chạm khắc trên đỉnh tex_aqueduct_stone (v in [0.85, 0.98])
                u_v = (w.y * 0.55 + 0.5) if ax >= ay else (w.x * 0.55 + 0.5)
                v_v = 0.86 + (lco.z / max(0.05, size[2]) + 0.5) * 0.10
                lp[uv_layer].uv = _clamp_uv(u_v, v_v, 0.84, 0.98)
            elif uv_mode == "wood":
                # Nửa trên tex_sluice_wood_bronze.png (v in [0.51, 0.98])
                if az >= ax and az >= ay:
                    lp[uv_layer].uv = _clamp_uv(lco.x * 0.8 + 0.5, 0.72 + lco.y * 0.25, 0.54, 0.96)
                elif ax >= ay and ax >= az:
                    t_z = max(0.0, min(1.0, (w.z - 2.80) / 0.85))
                    lp[uv_layer].uv = _clamp_uv(lco.y * 1.4 + 0.5, 0.52 + t_z * 0.44, 0.51, 0.98)
                else:
                    t_z = max(0.0, min(1.0, (w.z - 2.80) / 0.85))
                    lp[uv_layer].uv = _clamp_uv(w.x * 0.9 + 0.5, 0.52 + t_z * 0.44, 0.51, 0.98)
            elif uv_mode == "bronze_band":
                # Nửa dưới tex_sluice_wood_bronze.png vùng có đinh tán (v in [0.16, 0.34])
                if ax >= ay and ax >= az:
                    u_v = w.y * 1.6 + w.z * 1.1
                elif ay >= ax and ay >= az:
                    u_v = w.x * 1.6 + w.z * 0.8
                else:
                    u_v = w.x * 1.5 + w.y * 1.5
                t_loc = max(-0.5, min(0.5, lco.z / max(0.04, size[2]))) + 0.5
                lp[uv_layer].uv = _clamp_uv(u_v, 0.16 + t_loc * 0.18, 0.14, 0.36)
            elif uv_mode == "bronze_clean":
                # Vùng đồng rèn sạch cho dây xích & chi tiết nhỏ (v in [0.04, 0.16])
                u_v = (w.x + w.y + w.z) * 2.2
                v_v = 0.05 + ((lco.x + lco.z) * 0.08 + 0.05)
                lp[uv_layer].uv = _clamp_uv(u_v, v_v, 0.03, 0.17)
            else:
                # stone_dry: ánh xạ tuyến tính theo local coord vào vùng gạch đá khô (v in [0.35, 0.85])
                if az >= ax and az >= ay:
                    u_v = lco.x * 0.45 + 0.5
                    v_v = 0.38 + (lco.y / max(0.25, size[1]) + 0.5) * 0.44
                elif ax >= ay and ax >= az:
                    u_v = lco.y * 0.45 + 0.5
                    v_v = 0.36 + (lco.z / max(0.25, size[2]) + 0.5) * 0.46
                else:
                    u_v = lco.x * 0.45 + 0.5
                    v_v = 0.36 + (lco.z / max(0.25, size[2]) + 0.5) * 0.46
                lp[uv_layer].uv = _clamp_uv(u_v, v_v, 0.35, 0.85)


def add_cylinder_uv(
    bm,
    uv_layer,
    mat_xf: Matrix,
    radius1: float,
    radius2: float,
    depth: float,
    segs: int = 12,
    mat_idx: int = 0,
    uv_mode: str = "bronze_clean",
) -> list:
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
    )
    vs = ret["verts"]
    bmesh.ops.transform(bm, matrix=mat_xf, verts=vs)
    faces = list({f for v in vs for f in v.link_faces})
    inv_xf = mat_xf.inverted()
    for f in faces:
        f.material_index = mat_idx
        for lp in f.loops:
            lco = inv_xf @ lp.vert.co
            ang = math.atan2(lco.y, lco.x) / (2.0 * math.pi) + 0.5
            tz = (lco.z / max(0.01, depth)) + 0.5
            if uv_mode == "wood":
                lp[uv_layer].uv = _clamp_uv(ang * 2.0, 0.54 + tz * 0.42, 0.52, 0.96)
            elif uv_mode == "bronze_band":
                lp[uv_layer].uv = _clamp_uv(ang * 2.0, 0.16 + tz * 0.18, 0.14, 0.36)
            else:
                lp[uv_layer].uv = _clamp_uv(ang * 2.0, 0.04 + tz * 0.12, 0.03, 0.17)
    return faces


def add_chain_link(
    bm,
    uv_layer,
    center: tuple[float, float, float],
    yaw: float,
    height: float = 0.125,
    width: float = 0.088,
    bar: float = 0.024,
    mat_idx: int = 1,
) -> None:
    """Tạo 1 mắt xích khối vuông vát cạnh chắc khỏe bằng 4 thanh đồng khép kín."""
    xf = Matrix.Translation(center) @ Matrix.Rotation(yaw, 4, "Z")
    span_z = height - bar
    span_x = width - bar
    for sx in (-1.0, 1.0):
        add_box(
            bm,
            uv_layer,
            xf @ Matrix.Translation((sx * span_x * 0.5, 0.0, 0.0)),
            (bar, bar, height),
            bevel=0.004,
            mat_idx=mat_idx,
            uv_mode="bronze_clean",
        )
    for sz in (-1.0, 1.0):
        add_box(
            bm,
            uv_layer,
            xf @ Matrix.Translation((0.0, 0.0, sz * span_z * 0.5)),
            (width, bar, bar),
            bevel=0.004,
            mat_idx=mat_idx,
            uv_mode="bronze_clean",
        )


def add_stone_arch_voussoir(
    bm,
    uv_layer,
    center_z: float = 1.72,
    r_inner: float = 0.78,
    r_outer: float = 0.98,
    y_depth: float = 0.94,
    n_blocks: int = 9,
    mat_idx: int = 0,
) -> None:
    """Dựng vòm đá sa thạch gồm các viên đá hình nêm (voussoir) đỡ đáy máng nước."""
    for i in range(n_blocks):
        a0 = math.pi * (i / n_blocks)
        a1 = math.pi * ((i + 1) / n_blocks)
        is_keystone = i == (n_blocks // 2)
        ri = r_inner - (0.03 if is_keystone else 0.0)
        ro = r_outer + (0.04 if is_keystone else 0.0)
        hd = y_depth * 0.5 + (0.03 if is_keystone else 0.0)

        p_in0 = (math.cos(a0) * ri, center_z + math.sin(a0) * ri)
        p_in1 = (math.cos(a1) * ri, center_z + math.sin(a1) * ri)
        p_out0 = (math.cos(a0) * ro, center_z + math.sin(a0) * ro)
        p_out1 = (math.cos(a1) * ro, center_z + math.sin(a1) * ro)

        pts_front = [
            (p_in0[0], +hd, p_in0[1]),
            (p_out0[0], +hd, p_out0[1]),
            (p_out1[0], +hd, p_out1[1]),
            (p_in1[0], +hd, p_in1[1]),
        ]
        pts_back = [(x, -hd, z) for (x, _, z) in pts_front]
        vf = [bm.verts.new(p) for p in pts_front]
        vb = [bm.verts.new(p) for p in pts_back]

        faces = [
            bm.faces.new(vf),
            bm.faces.new(list(reversed(vb))),
        ]
        for k in range(4):
            nk = (k + 1) % 4
            faces.append(bm.faces.new((vf[k], vb[k], vb[nk], vf[nk])))
        for f in faces:
            f.material_index = mat_idx

        bmesh.ops.recalc_face_normals(bm, faces=faces)
        edges = list({e for f in faces for e in f.edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=0.012, segments=1, affect="EDGES", clamp_overlap=True)
        all_faces = _collect_box_faces_after_bevel(vf + vb, bev, mat_idx)
        bm.normal_update()

        for f in all_faces:
            n = f.normal
            ax, ay = abs(n.x), abs(n.y)
            for lp in f.loops:
                w = lp.vert.co
                u_v = (w.y * 0.55 + 0.5) if ax >= ay else (w.x * 0.55 + 0.5)
                v_v = 0.42 + ((w.z - center_z) / r_outer) * 0.34
                lp[uv_layer].uv = _clamp_uv(u_v, v_v, 0.36, 0.85)


def _finalize_mesh_object(
    name: str,
    bm,
    materials: list,
    collection,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    for f in bm.faces:
        f.smooth = False

    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()

    # Quy tắc Blender 5.2: poly.use_smooth = False, tuyệt đối không dùng use_auto_smooth
    for p in mesh.polygons:
        p.use_smooth = False

    for m in materials:
        mesh.materials.append(m)

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    collection.objects.link(obj)
    return obj


def build_frame(mat_stone, mat_wood, mat_bronze, col):
    """Dựng SluiceGateFrame: 2 trụ đá bậc thang, vòm đỡ, máng U chuẩn seam, xà & trống tời."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()

    # 1. Đoạn máng dẫn nước chữ U chuẩn seam (y in [-1.40, +1.40], x_in=±0.50, x_out=±0.80, z=2.55..3.50)
    # Bản đáy máng (tạo thành từng đoạn khớp thẳng, không bevel mép seam y=±1.40)
    add_box(
        bm,
        uv,
        Matrix.Translation((0.0, 0.0, 0.5 * (TROUGH_SLAB_BOT + TROUGH_FLOOR_Z))),
        (TROUGH_OUTER_HALF * 2.0, TROUGH_Y_HALF * 2.0, TROUGH_FLOOR_Z - TROUGH_SLAB_BOT),
        bevel=0.0,
        mat_idx=0,
        uv_mode="stone_trough_floor",
    )

    # Hai thành máng trái/phải tách khe trượt cửa tại y in [SLUICE_SLOT_Y0, SLUICE_SLOT_Y1]
    wall_h = TROUGH_WALL_TOP - TROUGH_FLOOR_Z  # 0.70m
    wall_zc = 0.5 * (TROUGH_FLOOR_Z + TROUGH_WALL_TOP)
    wall_w = TROUGH_OUTER_HALF - TROUGH_INNER_HALF  # 0.30m
    wall_xc = 0.5 * (TROUGH_INNER_HALF + TROUGH_OUTER_HALF)  # 0.65m

    rear_len = SLUICE_SLOT_Y0 - (-TROUGH_Y_HALF)  # 1.56m
    rear_yc = 0.5 * (-TROUGH_Y_HALF + SLUICE_SLOT_Y0)
    front_len = TROUGH_Y_HALF - SLUICE_SLOT_Y1  # 1.04m
    front_yc = 0.5 * (SLUICE_SLOT_Y1 + TROUGH_Y_HALF)

    slot_w = TROUGH_OUTER_HALF - 0.56  # 0.24m (lùi vào 0.06m so với mặt lòng máng ±0.50)
    slot_xc = 0.5 * (0.56 + TROUGH_OUTER_HALF)  # 0.68m
    slot_len = SLUICE_SLOT_Y1 - SLUICE_SLOT_Y0  # 0.20m

    for sx in (-1.0, 1.0):
        # Đoạn thành sau đến mép seam -1.40
        add_box(
            bm,
            uv,
            Matrix.Translation((sx * wall_xc, rear_yc, wall_zc)),
            (wall_w, rear_len, wall_h),
            bevel=0.0,
            mat_idx=0,
            uv_mode="stone_trough_wall",
        )
        # Đoạn thành trước đến mép seam +1.40
        add_box(
            bm,
            uv,
            Matrix.Translation((sx * wall_xc, front_yc, wall_zc)),
            (wall_w, front_len, wall_h),
            bevel=0.0,
            mat_idx=0,
            uv_mode="stone_trough_wall",
        )
        # Lưng khe dẫn hướng cửa đập
        add_box(
            bm,
            uv,
            Matrix.Translation((sx * slot_xc, SLUICE_Y_CENTER, wall_zc)),
            (slot_w, slot_len, wall_h),
            bevel=0.0,
            mat_idx=0,
            uv_mode="stone_trough_wall",
        )

    # 2. Hai trụ đá sa thạch bậc thang tại x = ±1.15m (z = 0.00..4.35m)
    for sx in (-1.0, 1.0):
        # Bệ chân tầng 1 (min_z = 0.000, phủ bì ±1.60m => tổng rộng 3.20m)
        add_box(bm, uv, Matrix.Translation((sx * 1.16, 0.0, 0.19)), (0.88, 1.32, 0.38), bevel=0.022, mat_idx=0, uv_mode="stone_dry")
        # Bệ chân tầng 2
        add_box(bm, uv, Matrix.Translation((sx * 1.15, 0.0, 0.55)), (0.78, 1.16, 0.34), bevel=0.018, mat_idx=0, uv_mode="stone_dry")
        # Thân trụ dưới chia 3 tầng khối đá đều nhau (z = 0.72..2.52m, mỗi tầng 0.60m)
        for tier_z in (1.02, 1.62, 2.22):
            add_box(bm, uv, Matrix.Translation((sx * 1.14, 0.0, tier_z)), (0.68, 1.00, 0.60), bevel=0.014, mat_idx=0, uv_mode="stone_dry")
        # Đai cổ đá ngang cao độ đáy máng (z = 2.48..2.78m)
        add_box(bm, uv, Matrix.Translation((sx * 1.15, 0.0, 2.63)), (0.76, 1.08, 0.30), bevel=0.018, mat_idx=0, uv_mode="stone_trim")
        # Thân trụ trên chia 2 tầng (z = 2.78..4.05m)
        add_box(bm, uv, Matrix.Translation((sx * 1.14, 0.0, 3.10)), (0.66, 0.94, 0.64), bevel=0.014, mat_idx=0, uv_mode="stone_dry")
        add_box(bm, uv, Matrix.Translation((sx * 1.14, 0.0, 3.735)), (0.66, 0.94, 0.63), bevel=0.014, mat_idx=0, uv_mode="stone_dry")
        # Gân pilaster chạm khắc mặt ngoài trụ (chia 3 đoạn khớp tầng đá)
        for pz, ph in ((1.62, 1.76), (3.415, 1.24)):
            add_box(bm, uv, Matrix.Translation((sx * 1.48, 0.0, pz)), (0.10, 0.44, ph), bevel=0.012, mat_idx=0, uv_mode="stone_dry")
        # Đầu trụ bậc thang (z = 4.05..4.35m)
        add_box(bm, uv, Matrix.Translation((sx * 1.14, 0.0, 4.125)), (0.74, 1.02, 0.15), bevel=0.014, mat_idx=0, uv_mode="stone_trim")
        add_box(bm, uv, Matrix.Translation((sx * 1.14, 0.0, 4.275)), (0.82, 1.10, 0.15), bevel=0.016, mat_idx=0, uv_mode="stone_dry")

        # Đá kê chân vòm gọn ở mặt trong 2 trụ (z = 1.60..1.74m)
        add_box(bm, uv, Matrix.Translation((sx * 0.78, 0.0, 1.66)), (0.12, 0.94, 0.16), bevel=0.012, mat_idx=0, uv_mode="stone_trim")
        # Khối tường chèn góc trên vòm (nằm gọn ngoài cung tròn voussoir để không thò góc vào lòng vòm)
        add_box(bm, uv, Matrix.Translation((sx * 0.74, 0.0, 2.42)), (0.16, 0.84, 0.26), bevel=0.010, mat_idx=0, uv_mode="stone_dry")

        # 4 công-xôn bậc đỡ dưới lòng máng vươn ra phía trước (+Y) và sau (-Y), dừng trước mép seam
        for sy in (-1.0, 1.0):
            add_box(bm, uv, Matrix.Translation((sx * 0.62, sy * 0.84, 2.44)), (0.24, 0.78, 0.22), bevel=0.014, mat_idx=0, uv_mode="stone_dry")
            add_box(bm, uv, Matrix.Translation((sx * 0.62, sy * 0.66, 2.22)), (0.22, 0.44, 0.22), bevel=0.014, mat_idx=0, uv_mode="stone_dry")

    # Vòm đá sa thạch gồm 9 viên đá nêm đỡ dưới đoạn máng nước
    add_stone_arch_voussoir(bm, uv, center_z=1.72, r_inner=0.78, r_outer=0.98, y_depth=0.94, n_blocks=9, mat_idx=0)

    # 3. Ray dẫn hướng bằng đồng cổ trong khe cửa đập + ngàm khóa mặt trước
    for sx in (-1.0, 1.0):
        # Ray kẹp trước & sau khe trượt (z = 2.80..4.20m)
        add_box(bm, uv, Matrix.Translation((sx * 0.545, SLUICE_SLOT_Y0 - 0.02, 3.50)), (0.06, 0.04, 1.40), bevel=0.006, mat_idx=2, uv_mode="bronze_clean")
        add_box(bm, uv, Matrix.Translation((sx * 0.545, SLUICE_SLOT_Y1 + 0.02, 3.50)), (0.06, 0.04, 1.40), bevel=0.006, mat_idx=2, uv_mode="bronze_clean")
        # Lưng ray đồng phía trên thành máng (z = 3.50..4.20m)
        add_box(bm, uv, Matrix.Translation((sx * 0.57, SLUICE_Y_CENTER, 3.85)), (0.05, 0.24, 0.70), bevel=0.006, mat_idx=2, uv_mode="bronze_band")
        # Đai giằng đồng neo ray vào trụ đá (ở z = 3.56 và z = 4.08)
        for tz in (3.56, 4.08):
            add_box(bm, uv, Matrix.Translation((sx * 0.70, SLUICE_Y_CENTER, tz)), (0.26, 0.16, 0.10), bevel=0.008, mat_idx=2, uv_mode="bronze_band")

        # Tay đòn ngàm khóa bằng đồng vươn từ mặt trước trụ (x=±0.85, y=+0.43) vào đế ổ khóa trung tâm (x=±0.25, y=+0.54)
        arm_xf = Matrix.Translation((sx * 0.55, 0.49, 3.65)) @ Matrix.Rotation(-sx * 0.18, 4, "Z")
        add_box(bm, uv, arm_xf, (0.62, 0.085, 0.12), bevel=0.008, mat_idx=2, uv_mode="bronze_band")

    # Đế ngàm giữ ổ khóa trung tâm tại (0.0, +0.52, 3.65), kết nối trực tiếp vào lưng ChainLockTarget (y=+0.55)
    add_box(bm, uv, Matrix.Translation((0.0, 0.52, 3.65)), (0.58, 0.14, 0.18), bevel=0.012, mat_idx=2, uv_mode="bronze_band")

    # 4. Xà ngang đá/gỗ trên đỉnh (z = 4.20..4.60m) & Trống tời đồng cổ (y = +0.26m, z = 4.35m)
    # Xà đá chính phía sau trống tời (y in [-0.44, +0.04], z = 4.20..4.56m)
    add_box(bm, uv, Matrix.Translation((0.0, -0.20, 4.32)), (3.02, 0.48, 0.24), bevel=0.018, mat_idx=0, uv_mode="stone_dry")
    add_box(bm, uv, Matrix.Translation((0.0, -0.20, 4.50)), (3.12, 0.54, 0.12), bevel=0.015, mat_idx=0, uv_mode="stone_trim")
    # Đá đỉnh vương miện chính giữa (đạt cao độ 4.60m)
    add_box(bm, uv, Matrix.Translation((0.0, -0.20, 4.52)), (0.76, 0.56, 0.16), bevel=0.015, mat_idx=0, uv_mode="stone_dry")

    # Hai dầm gỗ sồi & gối trục đồng đỡ trống tời nhô ra +0.26m
    for sx in (-1.0, 1.0):
        add_box(bm, uv, Matrix.Translation((sx * 0.76, 0.14, 4.22)), (0.16, 0.74, 0.16), bevel=0.012, mat_idx=1, uv_mode="wood")
        add_box(bm, uv, Matrix.Translation((sx * 0.76, SLUICE_Y_CENTER, 4.35)), (0.15, 0.20, 0.18), bevel=0.010, mat_idx=2, uv_mode="bronze_band")

    # Trống tời gỗ bọc đồng tại (0.0, +0.26, 4.35) quay trục theo phương X
    rot_x = Matrix.Rotation(math.pi * 0.5, 4, "Y")
    # Thân trống gỗ (x in [-0.54, +0.54])
    add_cylinder_uv(bm, uv, Matrix.Translation((0.0, SLUICE_Y_CENTER, 4.35)) @ rot_x, 0.145, 0.145, 1.14, segs=10, mat_idx=1, uv_mode="wood")
    # Trục đồng xuyên suốt
    add_cylinder_uv(bm, uv, Matrix.Translation((0.0, SLUICE_Y_CENTER, 4.35)) @ rot_x, 0.065, 0.065, 1.92, segs=8, mat_idx=2, uv_mode="bronze_clean")
    # Vòng đồng giữa & 2 đĩa bích 2 đầu trống + 2 cuộn xích đồng thẳng hàng xích cửa đập (x = ±0.40m)
    add_cylinder_uv(bm, uv, Matrix.Translation((0.0, SLUICE_Y_CENTER, 4.35)) @ rot_x, 0.175, 0.175, 0.10, segs=10, mat_idx=2, uv_mode="bronze_band")
    for sx in (-1.0, 1.0):
        add_cylinder_uv(bm, uv, Matrix.Translation((sx * 0.53, SLUICE_Y_CENTER, 4.35)) @ rot_x, 0.21, 0.21, 0.07, segs=12, mat_idx=2, uv_mode="bronze_band")
        add_cylinder_uv(bm, uv, Matrix.Translation((sx * 0.40, SLUICE_Y_CENTER, 4.35)) @ rot_x, 0.18, 0.18, 0.13, segs=10, mat_idx=2, uv_mode="bronze_band")

    # Bánh cóc & tay quay đồng ở đầu phải (+X) và bánh cóc trái (-X)
    add_cylinder_uv(bm, uv, Matrix.Translation((-0.90, SLUICE_Y_CENTER, 4.35)) @ rot_x, 0.19, 0.19, 0.06, segs=10, mat_idx=2, uv_mode="bronze_band")
    add_cylinder_uv(bm, uv, Matrix.Translation((+0.90, SLUICE_Y_CENTER, 4.35)) @ rot_x, 0.25, 0.25, 0.06, segs=12, mat_idx=2, uv_mode="bronze_band")
    for i in range(4):
        ang = i * math.pi * 0.25
        spoke_xf = Matrix.Translation((+0.91, SLUICE_Y_CENTER, 4.35)) @ Matrix.Rotation(ang, 4, "X")
        add_box(bm, uv, spoke_xf, (0.08, 0.49, 0.055), bevel=0.005, mat_idx=2, uv_mode="bronze_clean")
    # Tay quay tời
    add_box(bm, uv, Matrix.Translation((+1.00, SLUICE_Y_CENTER + 0.18, 4.35)), (0.14, 0.05, 0.05), bevel=0.005, mat_idx=1, uv_mode="wood")

    return _finalize_mesh_object("SluiceGateFrame", bm, [mat_stone, mat_wood, mat_bronze], col)


def build_sluice_blade(mat_wood, mat_bronze, col):
    """Dựng SluiceBlade: tấm cửa đập gỗ nẹp đồng (x in [-0.54, +0.54], z in [2.80, 3.65]) + 2 xích lên trống tời."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()

    # 1. 5 tấm ván gỗ sồi/tuyết tùng đứng khít nhau (x in [-0.52, +0.52], z in [2.81, 3.63], y=+0.26)
    n_planks = 5
    span_x = 1.04
    step_x = span_x / n_planks
    for i in range(n_planks):
        px = -span_x * 0.5 + (i + 0.5) * step_x
        add_box(
            bm,
            uv,
            Matrix.Translation((px, SLUICE_Y_CENTER, 3.22)),
            (step_x - 0.008, 0.13, 0.80),
            bevel=0.008,
            mat_idx=0,
            uv_mode="wood",
        )

    # 2. Khung nẹp đồng cổ & thanh giằng ngang/chéo (x in [-0.54, +0.54], z in [2.80, 3.65])
    # Đáy bịt đồng kín máng tại z = 2.80..2.89m
    add_box(bm, uv, Matrix.Translation((0.0, SLUICE_Y_CENTER, 2.845)), (1.08, 0.175, 0.09), bevel=0.008, mat_idx=1, uv_mode="bronze_band")
    # Đỉnh đồng nâng xích tại z = 3.55..3.65m
    add_box(bm, uv, Matrix.Translation((0.0, SLUICE_Y_CENTER, 3.60)), (1.08, 0.18, 0.10), bevel=0.008, mat_idx=1, uv_mode="bronze_band")
    # Thanh giằng đồng giữa
    add_box(bm, uv, Matrix.Translation((0.0, SLUICE_Y_CENTER, 3.22)), (1.02, 0.17, 0.09), bevel=0.008, mat_idx=1, uv_mode="bronze_band")
    # Thanh viền đứng 2 bên trượt vào ray (chạm đúng biên x = ±0.54)
    for sx in (-1.0, 1.0):
        add_box(bm, uv, Matrix.Translation((sx * 0.505, SLUICE_Y_CENTER, 3.22)), (0.07, 0.165, 0.68), bevel=0.006, mat_idx=1, uv_mode="bronze_band")

    # Thanh giằng chéo chữ V/X mặt trước & sau
    for sy in (-1.0, 1.0):
        for sx in (-1.0, 1.0):
            brace_xf = (
                Matrix.Translation((sx * 0.24, SLUICE_Y_CENTER + sy * 0.072, 3.22))
                @ Matrix.Rotation(sx * 0.56, 4, "Y")
            )
            add_box(bm, uv, brace_xf, (0.06, 0.036, 0.72), bevel=0.005, mat_idx=1, uv_mode="bronze_clean")

    # 3. Hai dây xích thô low-poly từ đỉnh cửa đập (z=3.65) lên cuốn vào trống tời (z=4.28)
    for sx in (-1.0, 1.0):
        cx = sx * 0.40
        # Cùm khuyên móc xích bắt bu-lông trên thanh đồng đỉnh cửa
        add_box(bm, uv, Matrix.Translation((cx, SLUICE_Y_CENTER, 3.67)), (0.11, 0.10, 0.07), bevel=0.006, mat_idx=1, uv_mode="bronze_band")
        # 7 mắt xích xoay xen kẽ 90° leo thẳng lên trống tời
        z_start = 3.715
        z_step = 0.088
        for k in range(7):
            yaw = 0.0 if (k % 2 == 0) else (math.pi * 0.5)
            add_chain_link(
                bm,
                uv,
                center=(cx, SLUICE_Y_CENTER, z_start + k * z_step),
                yaw=yaw,
                height=0.120,
                width=0.088,
                bar=0.025,
                mat_idx=1,
            )

    return _finalize_mesh_object("SluiceBlade", bm, [mat_wood, mat_bronze], col)


def build_chain_lock_target(mat_bronze, mat_target, col):
    """Dựng ChainLockTarget tại (0.0, +0.70, 3.65), hướng thẳng +Y (nghiêng nhẹ -3° để sáng đều mọi góc)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()

    # Nghiêng nhẹ -3° hướng về phía sân dưới (+Y) mà vẫn bắt sáng rực ở góc nhìn top-down
    tilt = Matrix.Rotation(math.radians(-3.0), 4, "X")
    # Hệ trục local của cone mặc định dựng dọc Z -> xoay +90° quanh X để mặt hướng +Y
    face_y = tilt @ Matrix.Rotation(math.pi * 0.5, 4, "X")

    # 1. Cổ đồng phía sau neo vào ngàm khóa ở mặt trước cổng (local y = -0.14..-0.02 -> world y ~ +0.55..+0.67)
    add_box(bm, uv, Matrix.Translation((0.0, -0.08, 0.0)), (0.34, 0.14, 0.24), bevel=0.012, mat_idx=0, uv_mode="bronze_band")

    # 2. Đế vành đồng bát giác dày dặn (radius = 0.39m, mat_bronze)
    add_cylinder_uv(bm, uv, Matrix.Translation((0.0, 0.01, 0.0)) @ face_y, 0.395, 0.365, 0.13, segs=8, mat_idx=0, uv_mode="bronze_band")

    # 8 vấu đinh tán đồng quanh vành bát giác + 2 tai móc xích 2 bên
    for i in range(8):
        ang = math.radians(i * 45.0 + 22.5)
        lx = math.cos(ang) * 0.355
        lz = math.sin(ang) * 0.355
        lug_xf = tilt @ Matrix.Translation((lx, 0.05, lz)) @ Matrix.Rotation(-ang, 4, "Y")
        add_box(bm, uv, lug_xf, (0.072, 0.072, 0.072), bevel=0.008, mat_idx=0, uv_mode="bronze_clean")

    for sx in (-1.0, 1.0):
        add_box(bm, uv, Matrix.Translation((sx * 0.40, -0.025, 0.0)), (0.095, 0.11, 0.16), bevel=0.010, mat_idx=0, uv_mode="bronze_band")

    # 3. Mặt huy hiệu khóa đỏ thẫm - hổ phách - vàng (radius = 0.32m, mat_target = 1, để lộ trọn tâm lỗ khóa)
    ret_disc = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=16,
        radius1=0.32,
        radius2=0.32,
        depth=0.055,
    )
    vs_d = ret_disc["verts"]
    disc_xf = tilt @ Matrix.Translation((0.0, 0.075, 0.0)) @ Matrix.Rotation(math.pi * 0.5, 4, "X")
    bmesh.ops.transform(bm, matrix=disc_xf, verts=vs_d)
    disc_faces = list({f for v in vs_d for f in v.link_faces})
    inv_tilt = tilt.inverted()
    for f in disc_faces:
        f.material_index = 1
        for lp in f.loops:
            lco = inv_tilt @ lp.vert.co
            u_val = lco.x / 0.65 + 0.5
            v_val = lco.z / 0.65 + 0.5
            lp[uv].uv = (max(0.01, min(0.99, u_val)), max(0.01, min(0.99, v_val)))

    # 4. 4 ngàm đồng kẹp giữ mặt bia tại 4 hướng (0/90/180/270°) giúp silhouette 3D sắc nét
    for ang_deg in (0, 90, 180, 270):
        ar = math.radians(ang_deg)
        cx = math.cos(ar) * 0.32
        cz = math.sin(ar) * 0.32
        claw_xf = tilt @ Matrix.Translation((cx, 0.085, cz)) @ Matrix.Rotation(-ar, 4, "Y")
        add_box(bm, uv, claw_xf, (0.090, 0.072, 0.062), bevel=0.008, mat_idx=0, uv_mode="bronze_clean")

    return _finalize_mesh_object("ChainLockTarget", bm, [mat_bronze, mat_target], col, location=(0.0, 0.69, 3.65))


def build_model() -> None:
    if HAS_PIL:
        stone_p, wb_p, target_p = generate_textures()
    else:
        subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
        stone_p = os.path.join(HERE, "tex_aqueduct_stone.png")
        wb_p = os.path.join(HERE, "tex_sluice_wood_bronze.png")
        target_p = os.path.join(HERE, "tex_chain_target.png")

    clear_scene()
    col = bpy.context.scene.collection

    mat_stone = make_mat("mat_aqueduct_stone", stone_p, roughness=0.88, metallic=0.0, tint=(0.82, 0.62, 0.38, 1.0))
    mat_wood = make_mat("mat_sluice_wood", wb_p, roughness=0.84, metallic=0.0, tint=(0.64, 0.42, 0.22, 1.0))
    mat_bronze = make_mat("mat_sluice_bronze", wb_p, roughness=0.42, metallic=0.68, tint=(0.74, 0.52, 0.24, 1.0))
    mat_target = make_mat("mat_chain_target", target_p, roughness=0.36, metallic=0.24, tint=(0.98, 0.72, 0.28, 1.0), emit_strength=0.95)

    build_frame(mat_stone, mat_wood, mat_bronze, col)
    build_sluice_blade(mat_wood, mat_bronze, col)
    build_chain_lock_target(mat_bronze, mat_target, col)

    blend_path = os.path.join(HERE, "aqueduct_sluice_gate.blend")
    glb_path = os.path.join(HERE, "aqueduct_sluice_gate.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print("DONE aqueduct_sluice_gate ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
