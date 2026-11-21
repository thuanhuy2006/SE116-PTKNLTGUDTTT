"""
Tạo asset 3D: Cột Đền Ai Cập Cổ Đại Chắn Quang Pháo (Cover Pillar)
Thư mục nguồn: assets/models/desert/cover_pillar/
Đầu ra:
  - tex_cover_pillar_sandstone.png (512x512 weathered carved desert sandstone)
  - tex_cover_pillar_carved.png    (512x512 aged antique frieze / bronze-ochre relief)
  - cover_pillar.blend, cover_pillar.glb
Quy ước: min_z = 0, cao ~6.50m, thân trụ khía rãnh tròn ~2.3m + đế ~2.9m + đá vụn chân trụ, không phát sáng neon.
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


def _noise_grid(h, w, scale, seed):
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw), dtype=np.float32)
    pil_l = Image.fromarray((grid * 255).astype(np.uint8), mode="L")
    resized = pil_l.resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(resized, dtype=np.float32) / 255.0


def generate_textures():
    S = 512
    # 1. Đá sa thạch cổ phong hóa tự nhiên đồng màu với nền phòng Boss
    n1 = _noise_grid(S, S, 32, 701)
    n2 = _noise_grid(S, S, 9, 702)
    n3 = _noise_grid(S, S, 3, 703)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    strata = np.sin(np.linspace(0.0, 12.0 * np.pi, S, dtype=np.float32))[:, None] * 0.035
    arr[..., 0] = 0.77 + (n1 - 0.5) * 0.14 + (n2 - 0.5) * 0.08 + (n3 - 0.5) * 0.04 + strata
    arr[..., 1] = 0.60 + (n1 - 0.5) * 0.12 + (n2 - 0.5) * 0.06 + (n3 - 0.5) * 0.03 + strata * 0.8
    arr[..., 2] = 0.39 + (n1 - 0.5) * 0.08 + (n2 - 0.5) * 0.04 + (n3 - 0.5) * 0.02 + strata * 0.5
    stone_img = Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), mode="RGB")
    sd = ImageDraw.Draw(stone_img, "RGBA")

    # Khe ghép khối đá & vết nứt phong hóa tự nhiên
    for y in (128, 256, 384):
        sd.line([(0, y), (S, y)], fill=(78, 52, 26, 150), width=4)
        sd.line([(0, y + 4), (S, y + 4)], fill=(238, 202, 146, 90), width=2)
    rng = np.random.default_rng(715)
    for _ in range(28):
        x0 = int(rng.integers(16, S - 40))
        y0 = int(rng.integers(16, S - 40))
        pts = [(x0, y0)]
        for _step in range(3):
            x0 += int(rng.integers(-18, 22))
            y0 += int(rng.integers(8, 24))
            pts.append((x0, y0))
        sd.line(pts, fill=(68, 44, 22, 115), width=2)
    stone_img = stone_img.filter(ImageFilter.SMOOTH)
    stone_p = os.path.join(OUT_DIR, "tex_cover_pillar_sandstone.png")
    stone_img.save(stone_p)

    # 2. Băng chạm khắc cổ điển màu sa thạch sẫm + đồng cổ (không neon)
    c1 = _noise_grid(S, S, 16, 720)
    c_img = Image.new("RGB", (S, S), (176, 134, 72))
    cd = ImageDraw.Draw(c_img, "RGBA")
    for x in range(0, S, 32):
        cd.rectangle([x + 3, 24, x + 28, S - 24], outline=(92, 62, 28, 175), width=3)
        cd.rectangle([x + 9, 48, x + 22, S - 48], fill=(142, 102, 48, 130))
    for y_band in (12, S - 18):
        cd.rectangle([0, y_band, S, y_band + 8], fill=(116, 78, 34, 190))
    carr = np.asarray(c_img, dtype=np.float32) / 255.0
    carr = np.clip(carr + (c1[..., None] - 0.5) * 0.08, 0.0, 1.0)
    carved_p = os.path.join(OUT_DIR, "tex_cover_pillar_carved.png")
    Image.fromarray((carr * 255).astype(np.uint8), mode="RGB").save(carved_p)
    return stone_p, carved_p


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_cover_pillar_sandstone.png"),
        os.path.join(OUT_DIR, "tex_cover_pillar_carved.png"),
    )


def make_tex_mat(name, img_path, roughness=0.88, metallic=0.0, tint=(1.0, 1.0, 1.0, 1.0)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(img_path)
    tx.image.pack()
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.25
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def add_lofted_rings(bm, rings, mat_idx=0, cap_bot=True, cap_top=True):
    if len(rings) < 2:
        return []
    ring_verts = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
    n = len(ring_verts[0])
    faces = []
    if cap_bot and n >= 3:
        faces.append(bm.faces.new(list(reversed(ring_verts[0]))))
    for ri in range(len(ring_verts) - 1):
        a = ring_verts[ri]
        b = ring_verts[ri + 1]
        for i in range(n):
            ni = (i + 1) % n
            faces.append(bm.faces.new([a[i], a[ni], b[ni], b[i]]))
    if cap_top and n >= 3:
        faces.append(bm.faces.new(ring_verts[-1]))
    for f in faces:
        f.material_index = mat_idx
    return [v for r in ring_verts for v in r]


def _chamfer_square_ring(half_w, z_v, bevel=0.14, chip_fn=None):
    """Vòng 8 điểm của bệ vuông vát góc, có thể nhấn mẻ nhẹ tự nhiên."""
    hw = half_w
    b = min(bevel, hw * 0.4)
    pts = [
        (-hw + b, -hw, z_v),
        (hw - b, -hw, z_v),
        (hw, -hw + b, z_v),
        (hw, hw - b, z_v),
        (hw - b, hw, z_v),
        (-hw + b, hw, z_v),
        (-hw, hw - b, z_v),
        (-hw, -hw + b, z_v),
    ]
    if chip_fn is not None:
        pts = [chip_fn(i, p) for i, p in enumerate(pts)]
    return pts


def _fluted_circle_ring(r_base, z_v, flutes=16, flute_depth=0.055, jitter_seed=0, jitter_amp=0.0):
    """Vòng tròn có khía rãnh dọc kiểu cột Ai Cập cổ điển (32 đỉnh cho 16 sống dọc sắc nét)."""
    n = flutes * 2
    ring = []
    for i in range(n):
        ang = 2.0 * math.pi * i / n
        is_ridge = (i % 2 == 0)
        r = r_base + (flute_depth * 0.7 if is_ridge else -flute_depth)
        if jitter_amp > 0.0:
            r += math.sin(i * 3.7 + jitter_seed * 2.1) * jitter_amp
        ring.append((math.cos(ang) * r, math.sin(ang) * r, z_v))
    return ring


def _round_ring(r_base, z_v, segs=32, flatten_to_square=0.0, wobble_amp=0.0, wobble_seed=0):
    ring = []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        c, s = math.cos(ang), math.sin(ang)
        r = r_base
        if flatten_to_square > 0.0:
            sq_r = r_base / max(abs(c), abs(s), 1e-4) * 0.88
            r = r_base * (1.0 - flatten_to_square) + sq_r * flatten_to_square
        if wobble_amp > 0.0:
            r += math.sin(ang * 5.0 + wobble_seed) * wobble_amp
        ring.append((c * r, s * r, z_v))
    return ring


def add_weathered_rock(bm, center, rx, ry, rz, yaw, seed, mat_idx=2):
    rng = np.random.default_rng(seed)
    ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
    vs = ret["verts"]
    ca, sa = math.cos(yaw), math.sin(yaw)
    cx, cy, cz = center
    for v in vs:
        jitter = 0.78 + float(rng.random()) * 0.36
        lx = v.co.x * rx * jitter
        ly = v.co.y * ry * jitter
        lz = max(-0.25, v.co.z) * rz * jitter
        wx = cx + lx * ca - ly * sa
        wy = cy + lx * sa + ly * ca
        wz = max(0.0, cz + lz)
        v.co = Vector((wx, wy, wz))
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat_idx


def apply_uvs(bm, scale=0.42):
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            p = loop.vert.co
            if az >= ax and az >= ay:
                u, v = p.x * scale, p.y * scale
            elif ax >= ay:
                u, v = p.y * scale, p.z * scale
            else:
                u, v = p.x * scale, p.z * scale
            loop[uv_layer].uv = (u, v)


def build_cover_pillar():
    stone_p, carved_p = ensure_textures()

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    col = scene.collection

    mat_stone = make_tex_mat("mat_pillar_sandstone", stone_p, roughness=0.89)
    mat_carved = make_tex_mat("mat_pillar_carved", carved_p, roughness=0.80)
    mat_dark = make_tex_mat(
        "mat_pillar_dark_stone",
        stone_p,
        roughness=0.93,
        tint=(0.56, 0.44, 0.30, 1.0),
    )
    mats = [mat_stone, mat_carved, mat_dark]
    S, C, D = 0, 1, 2

    bm = bmesh.new()

    # 1. Bệ đế vuông giật cấp hơi sứt mẻ tự nhiên (z = 0.0 .. 0.44)
    def base_chip(idx, pt):
        if idx in (2, 5):
            return (pt[0] * 0.94, pt[1] * 0.94, pt[2])
        return pt

    add_lofted_rings(bm, [
        _chamfer_square_ring(1.48, 0.00, bevel=0.14),
        _chamfer_square_ring(1.46, 0.28, bevel=0.14, chip_fn=base_chip),
        _chamfer_square_ring(1.36, 0.42, bevel=0.22, chip_fn=base_chip),
    ], mat_idx=D)

    # 2. Đế tròn giật bậc đệm chân cột (z = 0.42 .. 0.74)
    add_lofted_rings(bm, [
        _round_ring(1.34, 0.42, 32),
        _round_ring(1.30, 0.60, 32, wobble_amp=0.015, wobble_seed=2),
        _round_ring(1.22, 0.74, 32),
    ], mat_idx=S)

    # 3. Thân cột tròn khía 16 rãnh dọc gồm 4 đốt đá chồng lên nhau (z = 0.74 .. 4.94)
    drum_bounds = [
        (0.74, 1.77, 1.18, 1.14),
        (1.79, 2.82, 1.14, 1.10),
        (2.84, 3.87, 1.10, 1.06),
        (3.89, 4.92, 1.06, 1.02),
    ]
    for di, (z0, z1, r0, r1) in enumerate(drum_bounds):
        add_lofted_rings(bm, [
            _fluted_circle_ring(r0 * 0.96, z0, flutes=16, flute_depth=0.045, jitter_seed=di, jitter_amp=0.012),
            _fluted_circle_ring(r0, z0 + 0.08, flutes=16, flute_depth=0.058, jitter_seed=di, jitter_amp=0.014),
            _fluted_circle_ring(lerpf_val := (r0 + r1) * 0.5, (z0 + z1) * 0.5, flutes=16, flute_depth=0.060, jitter_seed=di + 4, jitter_amp=0.014),
            _fluted_circle_ring(r1, z1 - 0.08, flutes=16, flute_depth=0.058, jitter_seed=di + 7, jitter_amp=0.012),
            _fluted_circle_ring(r1 * 0.96, z1, flutes=16, flute_depth=0.045, jitter_seed=di + 9, jitter_amp=0.010),
        ], mat_idx=S)
        # Mạch vữa tối mảnh ngăn giữa các đốt đá cổ
        if di < len(drum_bounds) - 1:
            add_lofted_rings(bm, [
                _round_ring(r1 * 0.93, z1 - 0.01, 24),
                _round_ring(r1 * 0.93, z1 + 0.03, 24),
            ], mat_idx=D, cap_bot=False, cap_top=False)

    # 4. Vòng cổ chạm khắc hoa văn dưới đầu cột (z = 4.92 .. 5.30)
    add_lofted_rings(bm, [
        _round_ring(1.00, 4.92, 32),
        _round_ring(1.12, 5.01, 32),
        _round_ring(1.02, 5.10, 32),
        _round_ring(1.14, 5.19, 32),
        _round_ring(1.04, 5.30, 32),
    ], mat_idx=C)

    # 5. Đầu cột Hoa Sen / Giấy Cói Ai Cập loe mềm có 16 cánh nổi (z = 5.30 .. 6.14)
    add_lofted_rings(bm, [
        _fluted_circle_ring(1.04, 5.30, flutes=16, flute_depth=0.035),
        _fluted_circle_ring(1.14, 5.52, flutes=16, flute_depth=0.055),
        _fluted_circle_ring(1.32, 5.78, flutes=16, flute_depth=0.070),
        _fluted_circle_ring(1.46, 5.98, flutes=16, flute_depth=0.062),
        _fluted_circle_ring(1.42, 6.08, flutes=16, flute_depth=0.030),
        _round_ring(1.30, 6.14, 32),
    ], mat_idx=C)

    # 6. Đỉnh Abacus đá vuông hơi sứt góc trên đầu hoa sen (z = 6.14 .. 6.50)
    def cap_chip(idx, pt):
        if idx == 1:
            return (pt[0] * 0.91, pt[1] * 0.91, pt[2] - 0.03)
        return pt

    add_lofted_rings(bm, [
        _chamfer_square_ring(1.18, 6.14, bevel=0.14),
        _chamfer_square_ring(1.22, 6.26, bevel=0.12),
        _chamfer_square_ring(1.22, 6.42, bevel=0.12, chip_fn=cap_chip),
        _chamfer_square_ring(1.12, 6.50, bevel=0.16, chip_fn=cap_chip),
    ], mat_idx=S)

    # 7. Đá tảng rơi & ụ cát nhỏ tự nhiên ôm quanh chân đế (z = 0.0 .. 0.44)
    rubble_specs = [
        ((-1.42, -0.78, 0.14), 0.34, 0.24, 0.22, 0.45, 81),
        ((1.38, 0.88, 0.12), 0.30, 0.22, 0.18, -0.70, 82),
        ((-0.82, 1.46, 0.10), 0.28, 0.20, 0.16, 1.15, 83),
        ((1.12, -1.26, 0.11), 0.25, 0.21, 0.17, 0.22, 84),
        ((-1.58, 0.32, 0.08), 0.22, 0.18, 0.13, -0.35, 85),
    ]
    for c_pos, rx, ry, rz, yaw, seed_v in rubble_specs:
        add_weathered_rock(bm, c_pos, rx, ry, rz, yaw, seed_v, mat_idx=D if seed_v % 2 == 0 else S)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_uvs(bm, scale=0.40)

    mesh = bpy.data.meshes.new("PyramidCoverPillar_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    for m in mats:
        mesh.materials.append(m)

    obj = bpy.data.objects.new("PyramidCoverPillar", mesh)
    col.objects.link(obj)
    for poly in obj.data.polygons:
        poly.use_smooth = False

    min_z = min(v.co.z for v in obj.data.vertices)
    if abs(min_z) > 1e-4:
        for v in obj.data.vertices:
            v.co.z -= min_z
        obj.data.update()

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "cover_pillar.blend"))
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "cover_pillar.glb"),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
    )
    print(f"DONE cover_pillar ({len(obj.data.polygons)} polys)")


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build_cover_pillar()
