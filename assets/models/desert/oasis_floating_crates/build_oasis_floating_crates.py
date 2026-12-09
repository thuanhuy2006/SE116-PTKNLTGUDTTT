"""
Tạo asset 3D: Oasis Floating Crates (Cụm thùng gỗ & kiện hàng nổi – Bàn đạp Parkour)
Thư mục nguồn: assets/models/desert/oasis_floating_crates/
Đầu ra:
  - tex_crate_wood.png (512x512 ván gỗ thông/cedar ấm có vân gỗ, khe ván và vệt nước ẩm ở chân)
  - tex_crate_trim_rope.png (512x512 nửa trên: dây thừng gai bện vàng sẫm; nửa dưới: đai kim loại đồng cổ)
  - oasis_floating_crates.blend, oasis_floating_crates.glb
Kích thước chuẩn: ~1.75m (X rộng) x 1.65m (Blender Y / Godot Z sâu) x 0.78m (Blender Z / Godot Y cao), min_z = 0.0, mặt trước +Y Blender (-Z Godot).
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
    from mathutils import Euler, Matrix, Vector
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    from PIL import Image, ImageDraw
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

HERE = os.path.dirname(os.path.abspath(__file__))


def _noise_grid(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def generate_textures() -> tuple[str, str]:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")

    S = 512
    u = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]
    v_down = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]  # 0 at top row, 1 at bottom row
    v_up = 1.0 - v_down  # Blender UV v: 0 at bottom, 1 at top

    # 1. tex_crate_wood.png: ván gỗ thông/cedar ấm phơi nắng sa mạc có vân gỗ, khe ván & vệt nước ẩm ở chân
    n1 = _noise_grid(S, S, 24, 701)
    n2 = _noise_grid(S, S, 5, 702)
    grain = np.sin(u * 36.0 * math.pi + n1 * 4.6 + np.sin(v_up * 7.0) * 0.75) * 0.5 + 0.5

    plank_id = np.floor(u * 4.0).astype(np.int32) % 4
    plank_tone = np.array([1.02, 0.94, 1.06, 0.90], dtype=np.float32)[plank_id]

    warr = np.zeros((S, S, 3), dtype=np.float32)
    warr[..., 0] = (0.72 + grain * 0.15 + (n2 - 0.5) * 0.06) * plank_tone
    warr[..., 1] = (0.49 + grain * 0.11 + (n2 - 0.5) * 0.05) * plank_tone
    warr[..., 2] = (0.25 + grain * 0.06 + (n2 - 0.5) * 0.04) * plank_tone

    # Damp waterline staining near the bottom (v_up = 0.0 .. ~0.24)
    water_line = 0.21 + 0.03 * np.sin(u * 4.0 * math.pi + n1 * 2.2)
    wet_mask = np.clip((water_line - v_up) / 0.055, 0.0, 1.0)
    tide_rim = np.exp(-((v_up - water_line) / 0.020) ** 2)
    warr[..., 0] *= (1.0 - wet_mask * 0.48) * (1.0 - tide_rim * 0.20)
    warr[..., 1] *= (1.0 - wet_mask * 0.42) * (1.0 - tide_rim * 0.16)
    warr[..., 2] *= (1.0 - wet_mask * 0.35) * (1.0 - tide_rim * 0.10)

    wimg = Image.fromarray(np.clip(warr * 255, 0, 255).astype(np.uint8), mode="RGB")
    wd = ImageDraw.Draw(wimg, "RGBA")
    for px in (128, 256, 384):
        wd.line([(px, 0), (px, S)], fill=(54, 30, 14, 200), width=5)
        wd.line([(px + 5, 0), (px + 5, S)], fill=(235, 178, 114, 115), width=2)
    wd.line([(0, 0), (0, S)], fill=(54, 30, 14, 175), width=3)
    for nx in (32, 96, 160, 224, 288, 352, 416, 480):
        for ny in (36, 474):
            wd.ellipse([nx - 5, ny - 5, nx + 5, ny + 5], fill=(46, 28, 16, 215))
    wood_p = os.path.join(HERE, "tex_crate_wood.png")
    wimg.save(wood_p)

    # 2. tex_crate_trim_rope.png:
    #    - Nửa trên (v_up in [0.50, 1.00]): dây thừng gai bện vàng sẫm
    #    - Nửa dưới (v_up in [0.00, 0.50]): đai kim loại đồng cổ (antique bronze)
    rn1 = _noise_grid(S, S, 16, 711)
    rn2 = _noise_grid(S, S, 4, 712)
    braid_a = np.sin((u * 14.0 + v_up * 4.5) * 2.0 * math.pi + rn1 * 0.6)
    braid_b = np.sin((u * 34.0 - v_up * 10.0) * 2.0 * math.pi)
    rope_val = np.clip(0.88 + braid_a * 0.22 + braid_b * 0.08 + (rn2 - 0.5) * 0.10, 0.45, 1.22)

    mn1 = _noise_grid(S, S, 20, 721)
    mn2 = _noise_grid(S, S, 5, 722)
    metal_hammer = np.clip(0.95 + (mn1 - 0.5) * 0.22 + (mn2 - 0.5) * 0.14, 0.65, 1.20)
    patina = np.clip((mn1 - 0.58) * 2.4, 0.0, 0.30)

    tarr = np.zeros((S, S, 3), dtype=np.float32)
    top_half = v_up >= 0.50
    tarr[..., 0] = np.where(top_half, 0.74 * rope_val, 0.74 * metal_hammer * (1.0 - patina) + 0.30 * patina)
    tarr[..., 1] = np.where(top_half, 0.54 * rope_val, 0.50 * metal_hammer * (1.0 - patina) + 0.55 * patina)
    tarr[..., 2] = np.where(top_half, 0.23 * rope_val, 0.25 * metal_hammer * (1.0 - patina) + 0.46 * patina)

    timg = Image.fromarray(np.clip(tarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    td = ImageDraw.Draw(timg, "RGBA")
    td.rectangle([0, 256, S, 274], fill=(64, 42, 22, 180))
    td.rectangle([0, 492, S, S], fill=(64, 42, 22, 180))
    for rx in range(48, S, 96):
        td.ellipse([rx - 10, 384 - 10, rx + 10, 384 + 10], fill=(48, 30, 16, 220))
        td.ellipse([rx - 6, 384 - 6, rx + 6, 384 + 6], fill=(224, 168, 92, 240))
    trim_p = os.path.join(HERE, "tex_crate_trim_rope.png")
    timg.save(trim_p)

    return wood_p, trim_p


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, img_path: str, roughness: float = 0.86, tint=(1, 1, 1, 1), metallic: float = 0.0):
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
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def _clamp_uv(u: float, v: float, vmin: float = 0.02, vmax: float = 0.98) -> tuple[float, float]:
    return (u, max(vmin, min(vmax, v)))


def add_box_uv(
    bm,
    uv_layer,
    mat_xf: Matrix,
    size: tuple[float, float, float],
    bevel: float = 0.01,
    mat_idx: int = 0,
    uv_mode: str = "wood_vertical",
) -> None:
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    local_scale = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.transform(bm, matrix=mat_xf @ local_scale, verts=vs)
    faces = list({f for v in vs for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0005:
        edges = list({e for v in vs for e in v.link_edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
        for f in bev.get("faces", []):
            f.material_index = mat_idx
            faces.append(f)

    inv_xf = mat_xf.inverted()
    bm.normal_update()
    all_faces = list({f for f in faces if f.is_valid})
    for f in all_faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            wco = lp.vert.co
            lco = inv_xf @ wco
            if uv_mode == "metal":
                if az >= ax and az >= ay:
                    u = wco.x * 1.4 + wco.y * 1.4
                    v = 0.25 + lco.y * 0.24
                elif ax >= ay and ax >= az:
                    u = wco.y * 1.6
                    v = 0.25 + (lco.z / max(0.05, size[2])) * 0.28
                else:
                    u = wco.x * 1.6
                    v = 0.25 + (lco.z / max(0.05, size[2])) * 0.28
                lp[uv_layer].uv = _clamp_uv(u, v, 0.05, 0.45)
            elif uv_mode == "wood_rail_bottom":
                along = lco.x if size[0] >= size[1] else lco.y
                lp[uv_layer].uv = _clamp_uv(0.5 + along * 0.55, 0.03 + max(0.0, min(1.0, wco.z / 0.18)) * 0.16, 0.02, 0.22)
            elif uv_mode == "wood_rail_top":
                along = lco.x if size[0] >= size[1] else lco.y
                lp[uv_layer].uv = _clamp_uv(0.5 + along * 0.65, 0.58 + (lco.z / max(0.02, size[2])) * 0.25, 0.42, 0.96)
            elif uv_mode == "wood_lid":
                # Dry sunlit cedar planks along X on top lid
                u = lco.y * 1.8 + 0.5
                v = 0.68 + lco.x * 0.48
                lp[uv_layer].uv = _clamp_uv(u, v, 0.40, 0.96)
            elif uv_mode == "wood_brace":
                u = lco.x * 0.9 + 0.5
                v = 0.03 + (wco.z / 0.78) * 0.92
                lp[uv_layer].uv = _clamp_uv(u, v, 0.02, 0.97)
            else:
                if az >= ax and az >= ay:
                    if n.z < 0.0:
                        lp[uv_layer].uv = _clamp_uv(lco.x + 0.5, 0.08 + lco.y * 0.08, 0.02, 0.18)
                    else:
                        lp[uv_layer].uv = _clamp_uv(lco.x + 0.5, 0.68 + lco.y * 0.45, 0.40, 0.96)
                elif ax >= ay and ax >= az:
                    lp[uv_layer].uv = _clamp_uv(lco.y * 1.25 + 0.5, 0.02 + (wco.z / 0.78) * 0.94, 0.02, 0.97)
                else:
                    lp[uv_layer].uv = _clamp_uv(lco.x * 1.25 + 0.5, 0.02 + (wco.z / 0.78) * 0.94, 0.02, 0.97)


def add_crate(
    bm,
    uv_layer,
    center_xy: tuple[float, float],
    size_xyz: tuple[float, float, float],
    yaw: float,
    brace_flip: int = 1,
) -> None:
    W, D, H = size_xyz
    xf_base = Matrix.Translation((center_xy[0], center_xy[1], 0.0)) @ Matrix.Rotation(yaw, 4, "Z")

    post_w = 0.075
    rail_h = 0.075
    rail_t = 0.055

    # 1. Core inner wooden box
    core_h = H - 0.032
    add_box_uv(
        bm,
        uv_layer,
        xf_base @ Matrix.Translation((0.0, 0.0, 0.01 + core_h * 0.5)),
        (W - 0.055, D - 0.055, core_h),
        bevel=0.008,
        mat_idx=0,
        uv_mode="wood_vertical",
    )

    # 2. Top deck planks (4 beveled planks inside top rim)
    lid_w = W - post_w * 1.65
    lid_d = D - post_w * 1.65
    plank_n = 4
    plank_step = lid_d / plank_n
    for i in range(plank_n):
        py = -lid_d * 0.5 + (i + 0.5) * plank_step
        add_box_uv(
            bm,
            uv_layer,
            xf_base @ Matrix.Translation((0.0, py, H - 0.015)),
            (lid_w, plank_step - 0.009, 0.022),
            bevel=0.004,
            mat_idx=0,
            uv_mode="wood_lid",
        )

    # 3. 4 Vertical corner posts (z = 0.0 .. H)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            px = sx * (W * 0.5 - post_w * 0.5)
            py = sy * (D * 0.5 - post_w * 0.5)
            add_box_uv(
                bm,
                uv_layer,
                xf_base @ Matrix.Translation((px, py, H * 0.5)),
                (post_w, post_w, H),
                bevel=0.008,
                mat_idx=0,
                uv_mode="wood_vertical",
            )

    # 4. Bottom & Top horizontal frame rails
    for rz, uvm in (
        (rail_h * 0.5, "wood_rail_bottom"),
        (H - rail_h * 0.5, "wood_rail_top"),
    ):
        span_x = W - post_w * 1.6
        span_y = D - post_w * 1.6
        for sy in (-1.0, 1.0):
            add_box_uv(
                bm,
                uv_layer,
                xf_base @ Matrix.Translation((0.0, sy * (D * 0.5 - rail_t * 0.5), rz)),
                (span_x, rail_t, rail_h),
                bevel=0.006,
                mat_idx=0,
                uv_mode=uvm,
            )
        for sx in (-1.0, 1.0):
            add_box_uv(
                bm,
                uv_layer,
                xf_base @ Matrix.Translation((sx * (W * 0.5 - rail_t * 0.5), 0.0, rz)),
                (rail_t, span_y, rail_h),
                bevel=0.006,
                mat_idx=0,
                uv_mode=uvm,
            )

    # 5. Diagonal wooden cross-braces on all 4 sides
    bay_z_center = H * 0.5
    bay_h = H - rail_h * 1.75
    bay_w_x = W - post_w * 1.75
    bay_w_y = D - post_w * 1.75
    diag_x = math.hypot(bay_w_x, bay_h) - 0.03
    ang_x = math.atan2(bay_h, bay_w_x)
    diag_y = math.hypot(bay_w_y, bay_h) - 0.03
    ang_y = math.atan2(bay_h, bay_w_y)

    for idx, sy in enumerate((-1.0, 1.0)):
        sgn = brace_flip * (1 if idx == 0 else -1)
        xf_b = (
            xf_base
            @ Matrix.Translation((0.0, sy * (D * 0.5 - 0.022), bay_z_center))
            @ Matrix.Rotation(sgn * ang_x, 4, "Y")
        )
        add_box_uv(bm, uv_layer, xf_b, (diag_x, 0.036, 0.072), bevel=0.005, mat_idx=0, uv_mode="wood_brace")

    for idx, sx in enumerate((-1.0, 1.0)):
        sgn = brace_flip * (-1 if idx == 0 else 1)
        xf_b = (
            xf_base
            @ Matrix.Translation((sx * (W * 0.5 - 0.022), 0.0, bay_z_center))
            @ Matrix.Rotation(math.pi * 0.5, 4, "Z")
            @ Matrix.Rotation(sgn * ang_y, 4, "Y")
        )
        add_box_uv(bm, uv_layer, xf_b, (diag_y, 0.036, 0.072), bevel=0.005, mat_idx=0, uv_mode="wood_brace")

    # 6. Antique bronze corner brackets
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            cx_cap = sx * (W * 0.5 - 0.036)
            cy_cap = sy * (D * 0.5 - 0.036)
            add_box_uv(
                bm,
                uv_layer,
                xf_base @ Matrix.Translation((cx_cap, cy_cap, 0.048)),
                (0.086, 0.086, 0.094),
                bevel=0.005,
                mat_idx=2,
                uv_mode="metal",
            )
            add_box_uv(
                bm,
                uv_layer,
                xf_base @ Matrix.Translation((cx_cap, cy_cap, H - 0.042)),
                (0.086, 0.086, 0.094),
                bevel=0.005,
                mat_idx=2,
                uv_mode="metal",
            )
            add_box_uv(
                bm,
                uv_layer,
                xf_base @ Matrix.Translation((sx * (W * 0.5 - 0.105), sy * (D * 0.5 - 0.025), H - 0.034)),
                (0.11, 0.062, 0.052),
                bevel=0.004,
                mat_idx=2,
                uv_mode="metal",
            )
            add_box_uv(
                bm,
                uv_layer,
                xf_base @ Matrix.Translation((sx * (W * 0.5 - 0.025), sy * (D * 0.5 - 0.105), H - 0.034)),
                (0.062, 0.11, 0.052),
                bevel=0.004,
                mat_idx=2,
                uv_mode="metal",
            )


def add_barrel(
    bm,
    uv_layer,
    base_center: tuple[float, float, float],
    tilt_euler: tuple[float, float, float],
    height: float = 0.54,
    r_end: float = 0.195,
    r_belly: float = 0.248,
    segs: int = 12,
) -> Matrix:
    xf = Matrix.Translation(base_center) @ Euler(tilt_euler, "XYZ").to_matrix().to_4x4()

    profile = [
        (0.00, r_end),
        (0.22, r_end + (r_belly - r_end) * 0.72),
        (0.50, r_belly),
        (0.78, r_end + (r_belly - r_end) * 0.72),
        (1.00, r_end),
    ]
    rings = []
    for t, r in profile:
        z = t * height
        ring = []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            co = xf @ Vector((r * math.cos(ang), r * math.sin(ang), z))
            ring.append(bm.verts.new(co))
        rings.append((t, ring))

    wood_faces = []
    for k in range(len(rings) - 1):
        _, r0 = rings[k]
        _, r1 = rings[k + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            f.material_index = 0
            wood_faces.append(f)

    for is_top, z_inner, ring_verts in (
        (False, 0.03, rings[0][1]),
        (True, height - 0.03, rings[-1][1]),
    ):
        inner_r = r_end - 0.025
        inner_ring = []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            co = xf @ Vector((inner_r * math.cos(ang), inner_r * math.sin(ang), z_inner))
            inner_ring.append(bm.verts.new(co))
        for i in range(segs):
            ni = (i + 1) % segs
            if is_top:
                f = bm.faces.new((ring_verts[i], ring_verts[ni], inner_ring[ni], inner_ring[i]))
            else:
                f = bm.faces.new((ring_verts[ni], ring_verts[i], inner_ring[i], inner_ring[ni]))
            f.material_index = 0
            wood_faces.append(f)
        cap_verts = inner_ring if is_top else list(reversed(inner_ring))
        f_cap = bm.faces.new(cap_verts)
        f_cap.material_index = 0
        wood_faces.append(f_cap)

    for f in wood_faces:
        for lp in f.loops:
            wco = lp.vert.co
            lco = xf.inverted() @ wco
            ang = math.atan2(lco.y, lco.x) / (2.0 * math.pi) + 0.5
            v = 0.02 + (wco.z / 0.78) * 0.94
            lp[uv_layer].uv = _clamp_uv(ang * 2.0, v, 0.02, 0.97)

    def _barrel_r(t_val: float) -> float:
        return r_end + (r_belly - r_end) * math.sin(t_val * math.pi) ** 0.85

    hoop_specs = [(0.09, 0.030), (0.31, 0.032), (0.69, 0.032), (0.91, 0.030)]
    for t_c, half_h in hoop_specs:
        r0 = _barrel_r(max(0.0, t_c - half_h)) + 0.011
        r1 = _barrel_r(min(1.0, t_c + half_h)) + 0.011
        z0 = (t_c - half_h) * height
        z1 = (t_c + half_h) * height
        ring_in_b, ring_out_b, ring_out_t, ring_in_t = [], [], [], []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            ca, sa = math.cos(ang), math.sin(ang)
            ring_in_b.append(bm.verts.new(xf @ Vector(((r0 - 0.016) * ca, (r0 - 0.016) * sa, z0))))
            ring_out_b.append(bm.verts.new(xf @ Vector((r0 * ca, r0 * sa, z0))))
            ring_out_t.append(bm.verts.new(xf @ Vector((r1 * ca, r1 * sa, z1))))
            ring_in_t.append(bm.verts.new(xf @ Vector(((r1 - 0.016) * ca, (r1 - 0.016) * sa, z1))))
        hoop_faces = []
        for i in range(segs):
            ni = (i + 1) % segs
            hoop_faces.append(bm.faces.new((ring_out_b[i], ring_out_b[ni], ring_out_t[ni], ring_out_t[i])))
            hoop_faces.append(bm.faces.new((ring_in_t[i], ring_out_t[i], ring_out_t[ni], ring_in_t[ni])))
            hoop_faces.append(bm.faces.new((ring_out_b[i], ring_in_b[i], ring_in_b[ni], ring_out_b[ni])))
        for f in hoop_faces:
            f.material_index = 2
            for lp in f.loops:
                lco = xf.inverted() @ lp.vert.co
                ang = math.atan2(lco.y, lco.x) / (2.0 * math.pi) + 0.5
                v = 0.14 + ((lco.z - z0) / max(0.01, z1 - z0)) * 0.22
                lp[uv_layer].uv = _clamp_uv(ang * 2.5, v, 0.05, 0.45)

    return xf


def add_rope_tube(
    bm,
    uv_layer,
    points: list[Vector],
    radius: float = 0.022,
    segs: int = 6,
    closed: bool = True,
    mat_idx: int = 1,
) -> None:
    n_pts = len(points)
    if n_pts < 2:
        return

    rings = []
    cum_len = [0.0]
    for i in range(1, n_pts):
        cum_len.append(cum_len[-1] + (points[i] - points[i - 1]).length)

    for i, p in enumerate(points):
        if closed:
            p_prev = points[(i - 1) % n_pts]
            p_next = points[(i + 1) % n_pts]
            tang = (p_next - p_prev).normalized()
        else:
            if i == 0:
                tang = (points[1] - points[0]).normalized()
            elif i == n_pts - 1:
                tang = (points[-1] - points[-2]).normalized()
            else:
                tang = (points[i + 1] - points[i - 1]).normalized()
        if tang.length < 1e-6:
            tang = Vector((1.0, 0.0, 0.0))

        up = Vector((0.0, 0.0, 1.0)) if abs(tang.z) < 0.92 else Vector((1.0, 0.0, 0.0))
        side = tang.cross(up).normalized()
        binorm = side.cross(tang).normalized()

        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            offset = (side * math.cos(ang) + binorm * math.sin(ang)) * radius
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    n_seg_links = n_pts if closed else n_pts - 1
    for i in range(n_seg_links):
        ni = (i + 1) % n_pts
        r0 = rings[i]
        r1 = rings[ni]
        u0 = cum_len[i] * 2.6
        u1 = (cum_len[-1] + (points[0] - points[-1]).length) * 2.6 if (closed and ni == 0) else cum_len[ni] * 2.6
        for s in range(segs):
            ns = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))
            f.material_index = mat_idx
            v0 = 0.56 + (s / segs) * 0.36
            v1 = 0.56 + ((s + 1) / segs) * 0.36
            uvs = [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]
            for lp, uv_val in zip(f.loops, uvs):
                lp[uv_layer].uv = uv_val

    if not closed:
        for cap_ring, rev in ((rings[0], True), (rings[-1], False)):
            vs = list(reversed(cap_ring)) if rev else cap_ring
            f = bm.faces.new(vs)
            f.material_index = mat_idx
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.74)


def _crate_world_pt(cx: float, cy: float, yaw: float, lx: float, ly: float, z: float) -> Vector:
    ca, sa = math.cos(yaw), math.sin(yaw)
    return Vector((cx + lx * ca - ly * sa, cy + lx * sa + ly * ca, z))


def _twin_crates_hug_loop(
    c1_pos: tuple[float, float],
    c1_size: tuple[float, float, float],
    c1_yaw: float,
    c2_pos: tuple[float, float],
    c2_size: tuple[float, float, float],
    c2_yaw: float,
    z: float,
    pad: float = 0.018,
) -> list[Vector]:
    """Trace a tight perimeter loop hugging both crates along their wood walls & center seam (no mid-air shortcuts)."""
    hw1, hd1 = c1_size[0] * 0.5 + pad, c1_size[1] * 0.5 + pad
    hw2, hd2 = c2_size[0] * 0.5 + pad, c2_size[1] * 0.5 + pad

    c1_bl = _crate_world_pt(*c1_pos, c1_yaw, -hw1, -hd1, z)
    c1_br = _crate_world_pt(*c1_pos, c1_yaw, +hw1, -hd1, z)
    c1_fr = _crate_world_pt(*c1_pos, c1_yaw, +hw1, +hd1, z)
    c1_fl = _crate_world_pt(*c1_pos, c1_yaw, -hw1, +hd1, z)

    c2_bl = _crate_world_pt(*c2_pos, c2_yaw, -hw2, -hd2, z)
    c2_br = _crate_world_pt(*c2_pos, c2_yaw, +hw2, -hd2, z)
    c2_fr = _crate_world_pt(*c2_pos, c2_yaw, +hw2, +hd2, z)
    c2_fl = _crate_world_pt(*c2_pos, c2_yaw, -hw2, +hd2, z)

    # Seam anchor on C2's -X face level with C1's back, and on C1's +Y face level with C2's front
    back_seam = _crate_world_pt(*c2_pos, c2_yaw, -hw2, -hd2 * 0.55, z)
    front_seam = _crate_world_pt(*c1_pos, c1_yaw, hw1 * 0.92, +hd1, z)

    return [c1_bl, c1_br, back_seam, c2_bl, c2_br, c2_fr, c2_fl, front_seam, c1_fr, c1_fl]


def build_model() -> None:
    if HAS_PIL:
        wood_p, trim_p = generate_textures()
    else:
        subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
        wood_p = os.path.join(HERE, "tex_crate_wood.png")
        trim_p = os.path.join(HERE, "tex_crate_trim_rope.png")

    clear_scene()
    col = bpy.context.scene.collection

    mat_wood = make_mat("mat_crate_wood", wood_p, roughness=0.84, tint=(0.74, 0.51, 0.28, 1.0))
    mat_rope = make_mat("mat_crate_rope", trim_p, roughness=0.90, tint=(0.74, 0.56, 0.26, 1.0))
    mat_metal = make_mat("mat_crate_metal", trim_p, roughness=0.44, tint=(0.76, 0.54, 0.28, 1.0), metallic=0.68)

    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()

    # 1. Hai thùng kiện hàng gỗ vuông lớn ghép sát nhau, cùng cao độ đỉnh (z = 0.74 .. 0.775m)
    c1_pos = (-0.42, -0.29)
    c1_size = (0.85, 0.85, 0.77)
    c1_yaw = 0.06
    add_crate(bm, uv, c1_pos, c1_size, yaw=c1_yaw, brace_flip=1)

    c2_pos = (0.425, 0.06)
    c2_size = (0.81, 0.81, 0.74)
    c2_yaw = -0.07
    add_crate(bm, uv, c2_pos, c2_size, yaw=c2_yaw, brace_flip=-1)

    # 2. Một thùng rượu gỗ tròn nhỏ có đai đồng buộc nghiêng bên hông (+Y, -X pocket)
    barrel_base = (-0.29, 0.43, 0.17)
    barrel_tilt = (-0.48, -0.14, 0.20)
    barrel_xf = add_barrel(
        bm,
        uv,
        base_center=barrel_base,
        tilt_euler=barrel_tilt,
        height=0.54,
        r_end=0.195,
        r_belly=0.248,
        segs=12,
    )

    # 3. Hai vòng dây thừng bện chính ôm sát thành 2 kiện hàng (tại z=0.25m & z=0.49m, không cắt qua khoảng không)
    for z_loop, pad in ((0.25, 0.018), (0.49, 0.019)):
        crate_loop = _twin_crates_hug_loop(c1_pos, c1_size, c1_yaw, c2_pos, c2_size, c2_yaw, z_loop, pad=pad)
        add_rope_tube(bm, uv, crate_loop, radius=0.021, segs=6, closed=True, mat_idx=1)

    # 4. Vòng dây ôm chặt eo & chân thùng rượu, kéo thẳng về khóa vào dây buộc 2 kiện hàng
    for t_ring, r_ring in ((0.26, 0.258), (0.68, 0.256)):
        b_ring = [
            barrel_xf @ Vector((r_ring * math.cos(2.0 * math.pi * i / 12), r_ring * math.sin(2.0 * math.pi * i / 12), t_ring * 0.54))
            for i in range(12)
        ]
        add_rope_tube(bm, uv, b_ring, radius=0.020, segs=6, closed=True, mat_idx=1)

    # Dây neo từ hai bên hông thùng rượu kéo vào hai góc kiện hàng & nút thắt trung tâm
    knot_pos = Vector((-0.01, 0.20, 0.49))
    c1_fl_anchor = _crate_world_pt(*c1_pos, c1_yaw, -c1_size[0] * 0.5 - 0.015, c1_size[1] * 0.5 + 0.015, 0.49)
    c1_fl_low = _crate_world_pt(*c1_pos, c1_yaw, -c1_size[0] * 0.5 - 0.015, c1_size[1] * 0.5 + 0.015, 0.25)
    c2_fl_anchor = _crate_world_pt(*c2_pos, c2_yaw, -c2_size[0] * 0.5 - 0.015, c2_size[1] * 0.5 + 0.015, 0.49)

    lashing_left_hi = [
        c1_fl_anchor,
        barrel_xf @ Vector((-0.256, 0.04, 0.367)),
        barrel_xf @ Vector((-0.02, -0.256, 0.367)),
        barrel_xf @ Vector((0.250, -0.06, 0.367)),
        knot_pos,
    ]
    lashing_left_lo = [
        c1_fl_low,
        barrel_xf @ Vector((-0.256, 0.06, 0.14)),
        barrel_xf @ Vector((0.0, -0.255, 0.14)),
        barrel_xf @ Vector((0.252, -0.04, 0.14)),
        Vector((-0.01, 0.20, 0.25)),
    ]
    lashing_right = [
        knot_pos,
        barrel_xf @ Vector((0.22, 0.14, 0.367)),
        c2_fl_anchor,
    ]
    for strand in (lashing_left_hi, lashing_left_lo, lashing_right):
        add_rope_tube(bm, uv, strand, radius=0.019, segs=6, closed=False, mat_idx=1)

    # Dây giằng qua khe giữa 2 kiện hàng nối lên đỉnh & xuống nút thắt
    seam_pts = [
        Vector((0.00, -0.30, 0.745)),
        Vector((0.00, -0.10, 0.752)),
        Vector((0.00, 0.10, 0.745)),
        Vector((0.00, 0.17, 0.61)),
        knot_pos,
        Vector((-0.01, 0.20, 0.25)),
        Vector((-0.01, -0.05, 0.16)),
        Vector((0.00, -0.32, 0.25)),
        Vector((0.00, -0.34, 0.55)),
    ]
    add_rope_tube(bm, uv, seam_pts, radius=0.019, segs=6, closed=True, mat_idx=1)

    # 5. Nút thắt dây thừng lớn (cụm vòng xoắn + 2 đầu dây buông tự nhiên) tại mặt trước (+Y)
    knot_loop_a = [
        knot_pos + Vector((0.042 * math.cos(a), 0.028 * math.sin(a), 0.040 * math.sin(a)))
        for a in (i * math.pi / 4.0 for i in range(8))
    ]
    knot_loop_b = [
        knot_pos + Vector((-0.036 * math.cos(a), 0.032 * math.sin(a), 0.042 * math.cos(a)))
        for a in (i * math.pi / 4.0 for i in range(8))
    ]
    add_rope_tube(bm, uv, knot_loop_a, radius=0.023, segs=6, closed=True, mat_idx=1)
    add_rope_tube(bm, uv, knot_loop_b, radius=0.022, segs=6, closed=True, mat_idx=1)
    for dx, dy, dz_end in ((-0.035, 0.04, 0.30), (0.042, 0.035, 0.33)):
        tail = [
            knot_pos,
            knot_pos + Vector((dx * 0.6, dy * 0.8, -0.08)),
            knot_pos + Vector((dx, dy, dz_end - knot_pos.z)),
        ]
        add_rope_tube(bm, uv, tail, radius=0.018, segs=6, closed=False, mat_idx=1)

    # Nút thắt phụ trên khe giáp 2 thùng phía đỉnh
    top_knot = Vector((0.00, -0.10, 0.752))
    top_knot_loop = [
        top_knot + Vector((0.038 * math.cos(a), 0.038 * math.sin(a), 0.012 * math.sin(2 * a)))
        for a in (i * math.pi / 4.0 for i in range(8))
    ]
    add_rope_tube(bm, uv, top_knot_loop, radius=0.019, segs=6, closed=True, mat_idx=1)

    # Blender 5.2 flat shading rule: f.smooth = False on every face, never use use_auto_smooth
    bm.normal_update()
    for f in bm.faces:
        f.smooth = False

    mesh = bpy.data.meshes.new("OasisFloatingCrates_mesh")
    bm.to_mesh(mesh)
    bm.free()

    mesh.materials.append(mat_wood)
    mesh.materials.append(mat_rope)
    mesh.materials.append(mat_metal)

    obj = bpy.data.objects.new("OasisFloatingCrates", mesh)
    col.objects.link(obj)

    blend_path = os.path.join(HERE, "oasis_floating_crates.blend")
    glb_path = os.path.join(HERE, "oasis_floating_crates.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print("DONE oasis_floating_crates ->", glb_path)


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
