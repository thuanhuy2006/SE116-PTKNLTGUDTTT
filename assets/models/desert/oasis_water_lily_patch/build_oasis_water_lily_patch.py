"""
Tạo asset 3D: Oasis Water Lily Patch (Thảm hoa súng & lá sen nổi mặt hồ ốc đảo)
Thư mục nguồn: assets/models/desert/oasis_water_lily_patch/
Đầu ra:
  - tex_lily_pad_oasis.png
  - tex_lily_flower_oasis.png
  - oasis_water_lily_patch.blend
  - oasis_water_lily_patch.glb
Quy cách:
  - Quần thể 5 lá súng lớn nhỏ khác nhau (bán kính 0.32m..0.58m), khe khuyết V xoay hướng, mép uốn lượn nhẹ.
  - 2 đóa hoa súng ốc đảo: 1 đóa lớn nhiều cánh trắng kem ánh hồng phấn + nhụy vàng cam, 1 đóa nhỏ/nụ hé bên cạnh.
  - Kích thước mục tiêu: X ~ 2.25m, Blender Y ~ 2.10m, Blender Z ~ 0.28m, min_z = 0.0, mặt trước +Y.
"""
import math
import os
import subprocess
import sys
import numpy as np

try:
    import bpy
    import bmesh
    from mathutils import Vector, Matrix
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    from PIL import Image, ImageDraw, ImageFilter
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def _noise(h, w, s, seed):
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // s), max(2, w // s)
    g = rng.random((gh, gw), dtype=np.float32)
    img = Image.fromarray((g * 255).astype(np.uint8), "L").resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(img, np.float32) / 255.0


def generate_textures():
    S = 512

    # 1. tex_lily_pad_oasis.png: xanh ngọc lục bảo, gân lá tỏa tâm và viền đậm
    n1 = _noise(S, S, 24, 2101)
    n2 = _noise(S, S, 8, 2102)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / (S * 0.5) - 1.0
    rr = np.sqrt(xx * xx + yy * yy)

    center_glow = np.clip(1.0 - rr, 0.0, 1.0) ** 1.25
    rim_dark = np.clip((rr - 0.74) / 0.24, 0.0, 1.0) ** 1.5
    nv = (n1 - 0.5) * 0.08 + (n2 - 0.5) * 0.04

    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[..., 0] = np.clip(0.08 + 0.12 * center_glow - 0.04 * rim_dark + nv * 0.7, 0.0, 1.0)
    arr[..., 1] = np.clip(0.50 + 0.22 * center_glow - 0.23 * rim_dark + nv, 0.0, 1.0)
    arr[..., 2] = np.clip(0.32 + 0.11 * center_glow - 0.14 * rim_dark + nv * 0.8, 0.0, 1.0)

    pimg = Image.fromarray((arr * 255).astype(np.uint8), "RGB")
    pd = ImageDraw.Draw(pimg, "RGBA")
    cx, cy = S // 2, S // 2

    # Gân lá tỏa tâm (tránh góc 0° nơi có khe khuyết chữ V)
    vein_angles = [24, 52, 80, 108, 136, 165, 195, 224, 252, 280, 308, 336]
    for deg in vein_angles:
        a = math.radians(deg)
        x2, y2 = cx + math.cos(a) * 218, cy + math.sin(a) * 218
        pd.line([(cx, cy), (x2, y2)], fill=(138, 232, 168, 175), width=4)
        # Nhánh gân phụ chẽ chữ Y ở phần ngoài
        bx, by = cx + math.cos(a) * 116, cy + math.sin(a) * 116
        for da in (-0.19, 0.19):
            fx, fy = cx + math.cos(a + da) * 206, cy + math.sin(a + da) * 206
            pd.line([(bx, by), (fx, fy)], fill=(122, 218, 152, 125), width=2)

    pd.ellipse([cx - 13, cy - 13, cx + 13, cy + 13], fill=(165, 238, 156, 185))
    pd.ellipse([cx - 242, cy - 242, cx + 242, cy + 242], outline=(16, 74, 46, 225), width=14)
    pd.ellipse([cx - 232, cy - 232, cx + 232, cy + 232], outline=(24, 98, 60, 140), width=8)

    pad_p = os.path.join(OUT_DIR, "tex_lily_pad_oasis.png")
    pimg.filter(ImageFilter.SMOOTH).save(pad_p)

    # 2. tex_lily_flower_oasis.png: chuyển sắc hồng kem – vàng nghệ ở tâm (v: 0..0.24 nhụy vàng cam, 0.24..1 cánh hoa)
    fn = _noise(S, S, 16, 2201)
    v_grid = np.linspace(1.0, 0.0, S, dtype=np.float32)[:, None]  # Blender UV v=1 ở top ảnh, v=0 ở bottom ảnh
    u_grid = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]

    farr = np.zeros((S, S, 3), dtype=np.float32)

    # Vùng nhụy vàng cam (v < 0.24)
    st_t = np.clip(v_grid / 0.24, 0.0, 1.0)
    st_r = np.clip(0.98 + 0.02 * st_t + (fn - 0.5) * 0.04, 0.0, 1.0)
    st_g = np.clip(0.54 + 0.28 * st_t + (fn - 0.5) * 0.10, 0.0, 1.0)
    st_b = np.clip(0.06 + 0.12 * st_t + (fn - 0.5) * 0.05, 0.0, 1.0)

    # Vùng cánh hoa (v >= 0.24): vàng nghệ ở chân -> trắng kem sáng -> ánh hồng phấn ở đầu cánh & rìa
    tp = np.clip((v_grid - 0.24) / 0.76, 0.0, 1.0)
    edge_blush = np.clip(np.abs(u_grid - 0.5) * 2.0, 0.0, 1.0) ** 1.4
    streak = (np.sin(u_grid * math.pi * 16.0) * 0.5 + 0.5) * 0.025

    w_gold = np.clip(1.0 - tp / 0.26, 0.0, 1.0) ** 1.4
    w_pink = np.clip((tp - 0.36) / 0.64, 0.0, 1.0) ** 1.15
    pink_boost = np.clip(w_pink * 0.75 + edge_blush * 0.25 * np.clip(tp * 1.5, 0.0, 1.0), 0.0, 1.0)

    pet_r = np.clip(1.00 - 0.01 * pink_boost + streak * 0.2 + (fn - 0.5) * 0.02, 0.0, 1.0)
    pet_g = np.clip(0.97 - 0.18 * w_gold - 0.19 * pink_boost - streak + (fn - 0.5) * 0.02, 0.0, 1.0)
    pet_b = np.clip(0.95 - 0.68 * w_gold - 0.09 * pink_boost - streak * 0.7 + (fn - 0.5) * 0.02, 0.0, 1.0)

    mask_petal = (v_grid >= 0.24).astype(np.float32)
    farr[..., 0] = mask_petal * pet_r + (1.0 - mask_petal) * st_r
    farr[..., 1] = mask_petal * pet_g + (1.0 - mask_petal) * st_g
    farr[..., 2] = mask_petal * pet_b + (1.0 - mask_petal) * st_b

    flower_p = os.path.join(OUT_DIR, "tex_lily_flower_oasis.png")
    Image.fromarray((farr * 255).astype(np.uint8), "RGB").filter(ImageFilter.SMOOTH).save(flower_p)
    return pad_p, flower_p


def make_mat(name, img_path, roughness=0.72, tint=(1.0, 1.0, 1.0, 1.0)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = roughness
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path)
    tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_lily_pad_oasis.png"),
        os.path.join(OUT_DIR, "tex_lily_flower_oasis.png"),
    )


def add_lily_pad(bm, uv_layer, center_xy, radius, height, notch_angle_deg, notch_half_deg, wave_freq, wave_amp, wave_phase, segs=18):
    """Tạo 1 lá súng khuyết chữ V với gờ mép uốn lượn nhẹ, đáy chạm z = 0.0."""
    bot_c = bm.verts.new((0.0, 0.0, 0.0))
    top_c = bm.verts.new((0.0, 0.0, height * 0.88))
    ring_b, ring_m, ring_t = [], [], []

    for i in range(segs + 1):
        t = float(i) / segs
        a = math.radians(notch_half_deg + t * (360.0 - 2.0 * notch_half_deg))
        ca, sa = math.cos(a), math.sin(a)
        r_mod = radius * (1.0 + 0.030 * math.sin(a * (wave_freq - 1) + wave_phase))
        rim_wave = wave_amp * (0.55 + 0.45 * math.sin(a * wave_freq + wave_phase))

        ring_b.append(bm.verts.new((ca * r_mod * 0.94, sa * r_mod * 0.94, 0.0)))
        ring_m.append(bm.verts.new((ca * r_mod * 0.62, sa * r_mod * 0.62, height * 0.93)))
        ring_t.append(bm.verts.new((ca * r_mod, sa * r_mod, height + rim_wave)))

    pad_faces = []
    for i in range(segs):
        pad_faces.append(bm.faces.new((top_c, ring_m[i], ring_m[i + 1])))
        pad_faces.append(bm.faces.new((ring_m[i], ring_t[i], ring_t[i + 1], ring_m[i + 1])))
        pad_faces.append(bm.faces.new((bot_c, ring_b[i + 1], ring_b[i])))
        pad_faces.append(bm.faces.new((ring_b[i], ring_b[i + 1], ring_t[i + 1], ring_t[i])))

    # Bịt 2 vách khe khuyết chữ V
    pad_faces.append(bm.faces.new((bot_c, ring_b[0], ring_t[0], ring_m[0])))
    pad_faces.append(bm.faces.new((bot_c, ring_m[0], top_c)))
    pad_faces.append(bm.faces.new((ring_m[-1], ring_t[-1], ring_b[-1], bot_c)))
    pad_faces.append(bm.faces.new((top_c, ring_m[-1], bot_c)))

    # Gán UV theo tọa độ cục bộ trước khi xoay/dịch chuyển để gân lá tỏa đúng tâm
    for f in pad_faces:
        for lp in f.loops:
            v = lp.vert.co
            lp[uv_layer].uv = (v.x / radius * 0.46 + 0.5, v.y / radius * 0.46 + 0.5)

    pad_verts = list({v for f in pad_faces for v in f.verts})
    xf = Matrix.Translation((center_xy[0], center_xy[1], 0.0)) @ Matrix.Rotation(math.radians(notch_angle_deg), 4, "Z")
    bmesh.ops.transform(bm, matrix=xf, verts=pad_verts)
    bmesh.ops.recalc_face_normals(bm, faces=pad_faces)


def add_petal(bm, uv_layer, length, width, thickness, tilt, azimuth, rad_off, z_off, center_xyz, v_base=0.25, v_tip=0.98, cup_factor=0.09, tip_curl=-0.09):
    """Tạo 1 cánh hoa súng low-poly vuốt nhọn, hơi khum lòng thuyền."""
    wb, tb = width * 0.36, thickness * 0.55
    wm, tm = width, thickness * 0.48
    wu, tu = width * 0.46, thickness * 0.28
    cup = -width * cup_factor
    curl_u = length * tip_curl * 0.45

    verts_spec = [
        ((tb, 0.0, 0.0), (0.50, v_base)),
        ((0.0, wb * 0.5, 0.0), (0.82, v_base)),
        ((-tb, 0.0, 0.0), (0.50, v_base)),
        ((0.0, -wb * 0.5, 0.0), (0.18, v_base)),

        ((tm, 0.0, length * 0.42), (0.50, v_base + 0.42 * (v_tip - v_base))),
        ((cup, wm * 0.5, length * 0.42), (0.92, v_base + 0.42 * (v_tip - v_base))),
        ((-tm + cup * 0.5, 0.0, length * 0.42), (0.50, v_base + 0.42 * (v_tip - v_base))),
        ((cup, -wm * 0.5, length * 0.42), (0.08, v_base + 0.42 * (v_tip - v_base))),

        ((tu + curl_u, 0.0, length * 0.76), (0.50, v_base + 0.76 * (v_tip - v_base))),
        ((curl_u + cup * 0.5, wu * 0.5, length * 0.76), (0.76, v_base + 0.76 * (v_tip - v_base))),
        ((-tu + curl_u, 0.0, length * 0.76), (0.50, v_base + 0.76 * (v_tip - v_base))),
        ((curl_u + cup * 0.5, -wu * 0.5, length * 0.76), (0.24, v_base + 0.76 * (v_tip - v_base))),

        ((length * tip_curl, 0.0, length), (0.50, v_tip)),
    ]

    pverts = [bm.verts.new(co) for co, _ in verts_spec]
    uv_map = {pverts[i]: uv for i, (_, uv) in enumerate(verts_spec)}

    pfaces = [bm.faces.new((pverts[0], pverts[3], pverts[2], pverts[1]))]
    for ring0, ring1 in ((0, 4), (4, 8)):
        for k in range(4):
            kn = (k + 1) % 4
            pfaces.append(bm.faces.new((pverts[ring0 + k], pverts[ring0 + kn], pverts[ring1 + kn], pverts[ring1 + k])))
    tip_v = pverts[12]
    for k in range(4):
        kn = (k + 1) % 4
        pfaces.append(bm.faces.new((pverts[8 + k], pverts[8 + kn], tip_v)))

    for f in pfaces:
        for lp in f.loops:
            lp[uv_layer].uv = uv_map[lp.vert]

    xf = (
        Matrix.Translation(center_xyz)
        @ Matrix.Rotation(azimuth, 4, "Z")
        @ Matrix.Translation((rad_off, 0.0, z_off))
        @ Matrix.Rotation(tilt, 4, "Y")
    )
    bmesh.ops.transform(bm, matrix=xf, verts=pverts)
    bmesh.ops.recalc_face_normals(bm, faces=pfaces)
    return pfaces


def add_stamen_cluster(bm, uv_layer, center_xyz, dome_radius, dome_z, n_tips, tip_len):
    """Tạo nhụy vàng cam nổi ở tâm hoa."""
    ret = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=5, radius=dome_radius)
    dverts = ret["verts"]
    bmesh.ops.transform(
        bm,
        matrix=Matrix.Translation((center_xyz[0], center_xyz[1], center_xyz[2] + dome_z)) @ Matrix.Diagonal((1.0, 1.0, 0.62, 1.0)),
        verts=dverts,
    )
    dfaces = list({f for v in dverts for f in v.link_faces})
    for f in dfaces:
        for lp in f.loops:
            co = lp.vert.co
            dz = (co.z - (center_xyz[2] + dome_z)) / (dome_radius * 0.62)
            v_uv = 0.04 + max(0.0, min(1.0, (dz + 1.0) * 0.5)) * 0.16
            lp[uv_layer].uv = (0.5, v_uv)

    if n_tips > 0:
        for k in range(n_tips):
            a = 2.0 * math.pi * k / n_tips
            ret_t = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=4, radius1=dome_radius * 0.20, radius2=dome_radius * 0.08, depth=tip_len)
            tverts = ret_t["verts"]
            xf = (
                Matrix.Translation((center_xyz[0], center_xyz[1], center_xyz[2] + dome_z + dome_radius * 0.25))
                @ Matrix.Rotation(a, 4, "Z")
                @ Matrix.Translation((dome_radius * 0.85, 0.0, 0.0))
                @ Matrix.Rotation(0.32, 4, "Y")
                @ Matrix.Translation((0.0, 0.0, tip_len * 0.5))
            )
            bmesh.ops.transform(bm, matrix=xf, verts=tverts)
            tfaces = list({f for v in tverts for f in v.link_faces})
            for f in tfaces:
                for lp in f.loops:
                    lp[uv_layer].uv = (0.5, 0.10 + max(0.0, min(1.0, (lp.vert.co.z - center_xyz[2]) / 0.12)) * 0.11)


def finalize_mesh(bm, name, mat, col):
    for f in bm.faces:
        f.smooth = False
        f.material_index = 0
    me = bpy.data.meshes.new(name + "_mesh")
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj


def build():
    pad_p, flower_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mat_pad = make_mat("mat_lily_pad_oasis", pad_p, roughness=0.74, tint=(0.18, 0.62, 0.40, 1.0))
    mat_flower = make_mat("mat_lily_flower_oasis", flower_p, roughness=0.48, tint=(1.0, 0.91, 0.92, 1.0))

    # 1. Quần thể 5 lá súng lớn nhỏ (bán kính 0.32m..0.58m, tổng X ~ 2.25m, Y ~ 2.10m)
    bm_pads = bmesh.new()
    uv_pad = bm_pads.loops.layers.uv.verify()

    pads_spec = [
        # (center_xy, radius, height, notch_angle_deg, notch_half_deg, wave_freq, wave_amp, wave_phase)
        ((-0.18, -0.18), 0.57, 0.062, 215.0, 11.5, 5, 0.017, 0.4),   # Lá 1: lớn nhất (trung tâm - sau)
        ((0.62, 0.24),   0.49, 0.048, 52.0,  11.0, 6, 0.014, 1.7),   # Lá 2: lớn nhì (trước - trái theo hướng nhìn +Y)
        ((-0.68, 0.50),  0.44, 0.048, 130.0, 12.5, 5, 0.014, 2.8),   # Lá 3: trung bình (trước - phải)
        ((0.72, -0.63),  0.41, 0.056, 315.0, 11.5, 5, 0.015, 0.9),   # Lá 4: trung bình nhỏ (sau - trái)
        ((-0.04, 0.74),  0.33, 0.064, 265.0, 13.0, 4, 0.014, 2.1),   # Lá 5: nhỏ nhất (tiền cảnh giữa)
    ]
    for spec in pads_spec:
        add_lily_pad(bm_pads, uv_pad, *spec)

    # Đài xanh nhỏ đỡ dưới nụ hoa hé trên Lá 2 (gán UV vùng xanh đậm của lá)
    bud_pos = (0.37, 0.19, 0.046)
    for k in range(5):
        a = 2.0 * math.pi * k / 5.0 + 0.35
        calyx_faces = add_petal(
            bm_pads, uv_pad,
            length=0.125, width=0.058, thickness=0.018,
            tilt=0.84, azimuth=a, rad_off=0.026, z_off=0.002,
            center_xyz=bud_pos, v_base=0.78, v_tip=0.96, cup_factor=0.06, tip_curl=-0.04,
        )
        for f in calyx_faces:
            for lp in f.loops:
                lp[uv_pad].uv = (0.50, lp[uv_pad].uv.y)

    finalize_mesh(bm_pads, "LilyPads", mat_pad, col)

    # 2. Đóa hoa súng lớn đang nở rộ (trên Lá 1) — xòe mở khoe nhụy vàng cam rực rỡ
    bm_fl_main = bmesh.new()
    uv_fl_m = bm_fl_main.loops.layers.uv.verify()
    main_pos = (-0.12, -0.02, 0.058)

    layers_main = [
        # (count, rad_off, tilt, length, width, thickness, z_off, az_shift, v_base, v_tip, tip_curl)
        (8, 0.066, 1.18, 0.240, 0.104, 0.022, 0.012, 0.12, 0.25, 0.99, -0.06),  # Vòng ngoài xòe rộng
        (8, 0.056, 0.85, 0.228, 0.092, 0.020, 0.020, 0.51, 0.24, 0.97, -0.08),  # Vòng giữa so le
        (6, 0.042, 0.55, 0.225, 0.078, 0.018, 0.026, 0.28, 0.24, 0.94, -0.10),  # Vòng trong mở vừa (max Z ~ 0.276m)
    ]
    for n_pet, roff, tilt, plen, pw, pt, zoff, ashift, vb, vt, tcurl in layers_main:
        for k in range(n_pet):
            az = 2.0 * math.pi * k / n_pet + ashift
            add_petal(bm_fl_main, uv_fl_m, plen, pw, pt, tilt, az, roff, zoff, main_pos, vb, vt, cup_factor=0.07, tip_curl=tcurl)

    add_stamen_cluster(bm_fl_main, uv_fl_m, main_pos, dome_radius=0.062, dome_z=0.052, n_tips=10, tip_len=0.054)
    finalize_mesh(bm_fl_main, "Flower_Main", mat_flower, col)

    # 3. Đóa hoa súng nhỏ / nụ hé bên cạnh (trên Lá 2)
    bm_fl_bud = bmesh.new()
    uv_fl_b = bm_fl_bud.loops.layers.uv.verify()

    layers_bud = [
        (6, 0.036, 0.58, 0.185, 0.084, 0.020, 0.008, 0.20, 0.30, 0.99, -0.12),  # Vòng ngoài hé mở
        (5, 0.022, 0.28, 0.172, 0.068, 0.018, 0.015, 0.62, 0.26, 0.96, -0.16),  # Vòng trong ôm nụ
    ]
    for n_pet, roff, tilt, plen, pw, pt, zoff, ashift, vb, vt, tcurl in layers_bud:
        for k in range(n_pet):
            az = 2.0 * math.pi * k / n_pet + ashift
            add_petal(bm_fl_bud, uv_fl_b, plen, pw, pt, tilt, az, roff, zoff, bud_pos, vb, vt, cup_factor=0.08, tip_curl=tcurl)

    add_stamen_cluster(bm_fl_bud, uv_fl_b, bud_pos, dome_radius=0.032, dome_z=0.042, n_tips=5, tip_len=0.032)
    finalize_mesh(bm_fl_bud, "Flower_Bud", mat_flower, col)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "oasis_water_lily_patch.blend"))
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "oasis_water_lily_patch.glb"),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
    )
    print("DONE oasis_water_lily_patch")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build()
