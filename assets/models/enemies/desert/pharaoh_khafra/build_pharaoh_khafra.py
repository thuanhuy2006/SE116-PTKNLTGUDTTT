"""
Tạo model 3D có xương & animation: Pharaoh Khafra (Boss Hồi Sinh Ngôi Mộ Pharaoh)
Thư mục nguồn: assets/models/enemies/desert/pharaoh_khafra/
Đầu ra:
  - tex_pharaoh_bandage.png  (512x512 vải băng xác ướp cổ nứt sờn & chữ rune)
  - tex_pharaoh_body.png     (512x512 da đồng-huyền võ tối bắt sáng vừa)
  - tex_pharaoh_nemes.png    (512x512 sọc vàng hoàng gia & ngọc lam Ai Cập)
  - pharaoh_khafra.blend
  - pharaoh_khafra.glb       (Armature 17 xương, 3 mesh Body_Base / Stage1_Bandages / Stage2_SunAscended, 12 animation clips)
Quy ước: min_z = 0, mặt trước hướng -Y (sang GLB Y-up thành +Z), cao ~3.35m (GĐ1) / ~3.85m (GĐ2 lơ lửng).
"""
import math
import os
import subprocess
import sys
import numpy as np

try:
    import bpy
    import bmesh
    from mathutils import Vector, Matrix, Euler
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
    # 1. tex_pharaoh_bandage.png: băng vải xác ướp cổ màu ngà-cát ấm, nếp quấn chồng & sờn rách
    n1 = _noise_grid(S, S, 24, 501)
    n2 = _noise_grid(S, S, 6, 502)
    barr = np.zeros((S, S, 3), dtype=np.float32)
    barr[..., 0] = 0.80 + (n1 - 0.5) * 0.14 + (n2 - 0.5) * 0.06
    barr[..., 1] = 0.70 + (n1 - 0.5) * 0.13 + (n2 - 0.5) * 0.05
    barr[..., 2] = 0.49 + (n1 - 0.5) * 0.10 + (n2 - 0.5) * 0.04
    b_img = Image.fromarray(np.clip(barr * 255, 0, 255).astype(np.uint8), mode="RGB")
    bd = ImageDraw.Draw(b_img, "RGBA")
    for y in range(28, S, 56):
        bd.line([(0, y), (S, y + 14)], fill=(96, 72, 42, 185), width=5)
        bd.line([(0, y - 5), (S, y + 9)], fill=(248, 232, 192, 130), width=3)
    for y in range(44, S, 112):
        bd.line([(0, y + 10), (S, y - 8)], fill=(108, 80, 48, 135), width=4)
    # Vệt bụi cháy & chỉ vàng cổ mờ rải rác trên vải
    rng = np.random.default_rng(509)
    for _ in range(90):
        px = int(rng.integers(0, S))
        py = int(rng.integers(0, S))
        pw = int(rng.integers(10, 32))
        bd.line([(px, py), (px + pw, py + int(rng.integers(-6, 7)))], fill=(128, 92, 50, 90), width=2)
    b_img = b_img.filter(ImageFilter.SMOOTH_MORE)
    band_p = os.path.join(OUT_DIR, "tex_pharaoh_bandage.png")
    b_img.save(band_p)

    # 2. tex_pharaoh_body.png: da xác ướp hoàng gia màu đồng sậm-obsidian ánh tím than bắt sáng tốt
    on1 = _noise_grid(S, S, 20, 515)
    on2 = _noise_grid(S, S, 5, 516)
    oarr = np.zeros((S, S, 3), dtype=np.float32)
    oarr[..., 0] = 0.21 + (on1 - 0.5) * 0.08 + (on2 - 0.5) * 0.04
    oarr[..., 1] = 0.17 + (on1 - 0.5) * 0.06 + (on2 - 0.5) * 0.03
    oarr[..., 2] = 0.20 + (on1 - 0.5) * 0.07 + (on2 - 0.5) * 0.04
    body_img = Image.fromarray(np.clip(oarr * 255, 0, 255).astype(np.uint8), mode="RGB")
    ody = ImageDraw.Draw(body_img, "RGBA")
    for _ in range(150):
        px = int(rng.integers(0, S))
        py = int(rng.integers(0, S))
        ody.ellipse([px - 2, py - 2, px + 2, py + 2], fill=(120, 98, 72, 70))
    body_img = body_img.filter(ImageFilter.SMOOTH)
    body_p = os.path.join(OUT_DIR, "tex_pharaoh_body.png")
    body_img.save(body_p)

    # 3. tex_pharaoh_nemes.png: sọc vàng ròng & ngọc lam cổ điển hoàng gia Pharaoh
    nn = _noise_grid(S, S, 16, 521)
    n_img = Image.new("RGB", (S, S), (22, 118, 128))
    nd = ImageDraw.Draw(n_img, "RGBA")
    stripes = 8
    sh = S // stripes
    for si in range(stripes):
        y0 = si * sh
        y1 = y0 + sh
        is_gold = (si % 2 == 0)
        base_col = (238, 186, 56, 255) if is_gold else (20, 118, 130, 255)
        hi_col = (255, 222, 120, 155) if is_gold else (56, 174, 184, 145)
        nd.rectangle([0, y0, S, y1], fill=base_col)
        nd.rectangle([0, y0 + 5, S, y0 + 13], fill=hi_col)
        nd.line([(0, y0), (S, y0)], fill=(36, 26, 18, 215), width=4)
        nd.line([(0, y1 - 2), (S, y1 - 2)], fill=(36, 26, 18, 195), width=3)
    narr = np.asarray(n_img, dtype=np.float32) / 255.0
    narr = np.clip(narr + (nn[..., None] - 0.5) * 0.06, 0.0, 1.0)
    nemes_p = os.path.join(OUT_DIR, "tex_pharaoh_nemes.png")
    Image.fromarray((narr * 255).astype(np.uint8), mode="RGB").save(nemes_p)
    return band_p, body_p, nemes_p


def ensure_textures():
    if HAS_PIL:
        return generate_textures()
    subprocess.check_call(["python", os.path.abspath(__file__), "--textures"])
    return (
        os.path.join(OUT_DIR, "tex_pharaoh_bandage.png"),
        os.path.join(OUT_DIR, "tex_pharaoh_body.png"),
        os.path.join(OUT_DIR, "tex_pharaoh_nemes.png"),
    )


def make_tex_mat(name, img_path, roughness=0.82, metallic=0.05, tint=(1, 1, 1, 1), emit=0.0):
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
        bsdf.inputs["Specular IOR Level"].default_value = 0.30
    if emit > 0.0 and "Emission Color" in bsdf.inputs:
        nt.links.new(tx.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit
    nt.nodes.active = tx
    mat.diffuse_color = tint
    return mat


def make_solid_mat(name, rgba, roughness=0.35, metallic=0.0, emit_col=None, emit_energy=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.35
    if emit_energy > 0.0 and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = emit_col if emit_col is not None else rgba
        bsdf.inputs["Emission Strength"].default_value = emit_energy
    mat.diffuse_color = rgba
    return mat


def make_oct_ring(cx, cy, z, rx, ry, bevel=0.38):
    c1 = 1.0
    c2 = 1.0 - bevel
    pts = [
        (-c2, -c1), (c2, -c1), (c1, -c2), (c1, c2),
        (c2, c1), (-c2, c1), (-c1, c2), (-c1, -c2),
    ]
    return [(cx + px * rx, cy + py * ry, z) for px, py in pts]


class SkinnedMeshBuilder:
    """Trợ giúp dựng bmesh đa giác sắc nét và ghi nhận chính xác xương gắn cho từng đỉnh."""

    def __init__(self, obj_name, mat_list, nemes_slot=3):
        self.obj_name = obj_name
        self.mat_list = mat_list
        self.nemes_slot = nemes_slot
        self.bm = bmesh.new()
        self.vert_records = []  # [(BMVert, bone_name), ...]

    def _record_verts(self, verts, bone_name):
        for v in verts:
            self.vert_records.append((v, bone_name))
        return verts

    def add_box(self, center, size_xyz, mat_idx, bone_name, rot_euler=(0.0, 0.0, 0.0)):
        sx, sy, sz = size_xyz
        xf = (
            Matrix.Translation(center)
            @ Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
            @ Matrix.Diagonal((sx, sy, sz, 1.0))
        )
        ret = bmesh.ops.create_cube(self.bm, size=1.0)
        vs = ret["verts"]
        bmesh.ops.transform(self.bm, matrix=xf, verts=vs)
        for f in {f for v in vs for f in v.link_faces}:
            f.material_index = mat_idx
        return self._record_verts(vs, bone_name)

    def add_tapered_prism(self, p0, p1, sx0, sy0, sx1, sy1, mat_idx, bone_name):
        p0v = Vector(p0)
        p1v = Vector(p1)
        dz = (p1v - p0v).length
        if dz < 1e-5:
            return []
        hx0, hy0 = sx0 * 0.5, sy0 * 0.5
        hx1, hy1 = sx1 * 0.5, sy1 * 0.5
        r0 = [Vector((-hx0, -hy0, 0.0)), Vector((hx0, -hy0, 0.0)), Vector((hx0, hy0, 0.0)), Vector((-hx0, hy0, 0.0))]
        r1 = [Vector((-hx1, -hy1, dz)), Vector((hx1, -hy1, dz)), Vector((hx1, hy1, dz)), Vector((-hx1, hy1, dz))]
        z_dir = (p1v - p0v).normalized()
        quat = Vector((0.0, 0.0, 1.0)).rotation_difference(z_dir)
        xf = Matrix.Translation(p0v) @ quat.to_matrix().to_4x4()
        v0 = [self.bm.verts.new(xf @ pt) for pt in r0]
        v1 = [self.bm.verts.new(xf @ pt) for pt in r1]
        faces = [
            self.bm.faces.new([v0[3], v0[2], v0[1], v0[0]]),
            self.bm.faces.new([v1[0], v1[1], v1[2], v1[3]]),
        ]
        for i in range(4):
            ni = (i + 1) % 4
            faces.append(self.bm.faces.new([v0[i], v0[ni], v1[ni], v1[i]]))
        for f in faces:
            f.material_index = mat_idx
        return self._record_verts(v0 + v1, bone_name)

    def add_lofted_rings(self, rings, mat_idx, bone_name, cap_bot=True, cap_top=True):
        if len(rings) < 2:
            return []
        ring_verts = [[self.bm.verts.new(Vector(p)) for p in ring] for ring in rings]
        n = len(ring_verts[0])
        faces = []
        if cap_bot and n >= 3:
            faces.append(self.bm.faces.new(list(reversed(ring_verts[0]))))
        for ri in range(len(ring_verts) - 1):
            a = ring_verts[ri]
            b = ring_verts[ri + 1]
            for i in range(n):
                ni = (i + 1) % n
                faces.append(self.bm.faces.new([a[i], a[ni], b[ni], b[i]]))
        if cap_top and n >= 3:
            faces.append(self.bm.faces.new(ring_verts[-1]))
        for f in faces:
            f.material_index = mat_idx
        all_v = [v for r in ring_verts for v in r]
        return self._record_verts(all_v, bone_name)

    def add_cylinder_seg(self, p0, p1, r0, r1, mat_idx, bone_name, segs=8):
        p0v = Vector(p0)
        p1v = Vector(p1)
        vec = p1v - p0v
        length = vec.length
        if length < 1e-5:
            return []
        ret = bmesh.ops.create_cone(
            self.bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r0, radius2=r1, depth=length
        )
        vs = ret["verts"]
        quat = Vector((0.0, 0.0, 1.0)).rotation_difference(vec.normalized())
        xf = Matrix.Translation((p0v + p1v) * 0.5) @ quat.to_matrix().to_4x4()
        bmesh.ops.transform(self.bm, matrix=xf, verts=vs)
        for f in {f for v in vs for f in v.link_faces}:
            f.material_index = mat_idx
        return self._record_verts(vs, bone_name)

    def add_gem(self, center, scale_xyz, mat_idx, bone_name, rot_euler=(0.0, 0.0, 0.0)):
        ret = bmesh.ops.create_icosphere(self.bm, subdivisions=1, radius=0.5)
        vs = ret["verts"]
        xf = (
            Matrix.Translation(center)
            @ Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
            @ Matrix.Diagonal((scale_xyz[0], scale_xyz[1], scale_xyz[2], 1.0))
        )
        bmesh.ops.transform(self.bm, matrix=xf, verts=vs)
        for f in {f for v in vs for f in v.link_faces}:
            f.material_index = mat_idx
        return self._record_verts(vs, bone_name)

    def finalize_object(self, arm_obj, collection):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.verts.ensure_lookup_table()
        self.bm.verts.index_update()

        uv = self.bm.loops.layers.uv.verify()
        for f in self.bm.faces:
            f.smooth = False
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            is_nemes = (f.material_index == self.nemes_slot)
            for lp in f.loops:
                v = lp.vert.co
                if is_nemes:
                    lp[uv].uv = ((v.x + v.y) * 0.65 + 0.5, v.z * 1.35)
                elif az >= ax and az >= ay:
                    lp[uv].uv = (v.x * 0.55 + 0.5, v.y * 0.55 + 0.5)
                elif ax >= ay and ax >= az:
                    lp[uv].uv = (v.y * 0.55 + 0.5, v.z * 0.55 + 0.5)
                else:
                    lp[uv].uv = (v.x * 0.55 + 0.5, v.z * 0.55 + 0.5)

        bone_groups = {}
        for v, bname in self.vert_records:
            bone_groups.setdefault(bname, []).append(v.index)

        mesh = bpy.data.meshes.new(self.obj_name + "_mesh")
        self.bm.normal_update()
        self.bm.to_mesh(mesh)
        self.bm.free()

        for m in self.mat_list:
            mesh.materials.append(m)

        obj = bpy.data.objects.new(self.obj_name, mesh)
        collection.objects.link(obj)
        for poly in obj.data.polygons:
            poly.use_smooth = False

        # Gắn xương cha Armature & vertex group 1.0 cho từng bộ phận
        obj.parent = arm_obj
        mod = obj.modifiers.new(name="Armature", type="ARMATURE")
        mod.object = arm_obj
        mod.use_vertex_groups = True

        for bname, indices in bone_groups.items():
            vg = obj.vertex_groups.get(bname) or obj.vertex_groups.new(name=bname)
            vg.add(indices, 1.0, "REPLACE")

        return obj


def build_armature(collection):
    arm_data = bpy.data.armatures.new("Armature")
    arm_obj = bpy.data.objects.new("Armature", arm_data)
    collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    ebones = arm_data.edit_bones
    specs = [
        # (name, head, tail, parent, use_connect)
        ("Root", (0.0, 0.0, 0.00), (0.0, 0.0, 0.35), None, False),
        ("Pelvis", (0.0, 0.0, 1.15), (0.0, 0.0, 1.42), "Root", False),
        ("Spine", (0.0, 0.0, 1.42), (0.0, 0.0, 1.78), "Pelvis", True),
        ("Chest", (0.0, 0.0, 1.78), (0.0, 0.0, 2.28), "Spine", True),
        ("SunDisk", (0.0, 0.48, 2.28), (0.0, 0.80, 2.28), "Chest", False),
        ("Neck", (0.0, 0.0, 2.28), (0.0, 0.0, 2.48), "Chest", True),
        ("Head", (0.0, 0.0, 2.48), (0.0, 0.0, 3.04), "Neck", True),
        ("Shoulder_L", (-0.18, 0.0, 2.20), (-0.48, 0.0, 2.18), "Chest", False),
        ("UpperArm_L", (-0.48, 0.0, 2.18), (-0.56, 0.0, 1.68), "Shoulder_L", True),
        ("Forearm_L", (-0.56, 0.0, 1.68), (-0.58, -0.14, 1.24), "UpperArm_L", True),
        ("Hand_L", (-0.58, -0.14, 1.24), (-0.58, -0.22, 1.04), "Forearm_L", True),
        ("Shoulder_R", (0.18, 0.0, 2.20), (0.48, 0.0, 2.18), "Chest", False),
        ("UpperArm_R", (0.48, 0.0, 2.18), (0.58, -0.04, 1.70), "Shoulder_R", True),
        ("Forearm_R", (0.58, -0.04, 1.70), (0.62, -0.34, 1.56), "UpperArm_R", True),
        ("Hand_R", (0.62, -0.34, 1.56), (0.64, -0.46, 1.54), "Forearm_R", True),
        ("Staff", (0.64, -0.44, 1.55), (0.64, -0.44, 2.95), "Hand_R", False),
        ("Thigh_L", (-0.19, 0.0, 1.15), (-0.20, -0.02, 0.62), "Pelvis", False),
        ("Shin_L", (-0.20, -0.02, 0.62), (-0.20, -0.02, 0.02), "Thigh_L", True),
        ("Thigh_R", (0.19, 0.0, 1.15), (0.20, -0.02, 0.62), "Pelvis", False),
        ("Shin_R", (0.20, -0.02, 0.62), (0.20, -0.02, 0.02), "Thigh_R", True),
    ]
    created = {}
    rest_mats = {}
    for bname, h, t, p_name, conn in specs:
        eb = ebones.new(bname)
        eb.head = Vector(h)
        eb.tail = Vector(t)
        if p_name:
            eb.parent = created[p_name]
            eb.use_connect = conn
        created[bname] = eb

    bpy.context.view_layer.update()
    for bname, eb in created.items():
        rest_mats[bname] = eb.matrix.to_3x3().copy()

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj, rest_mats


def populate_body_base(mb, slots):
    BO, BDK, GO, NE, GEM, EYE = slots["BODY"], slots["BODY_DK"], slots["GOLD"], slots["NEMES"], slots["GEM"], slots["EYE"]

    # 1. Đôi chân, giáp ống đồng vàng & dép Pharaoh (min_z = 0.00)
    for sx, side in ((-1.0, "L"), (1.0, "R")):
        cx = sx * 0.20
        thigh_b = "Thigh_" + side
        shin_b = "Shin_" + side
        # Bàn chân & dép hoàng gia (min_z = 0.00)
        mb.add_lofted_rings([
            make_oct_ring(cx, -0.06, 0.00, 0.11, 0.19, 0.28),
            make_oct_ring(cx, -0.05, 0.08, 0.10, 0.18, 0.30),
            make_oct_ring(cx, -0.02, 0.14, 0.085, 0.10, 0.35),
        ], GO, shin_b)
        mb.add_cylinder_seg((cx, -0.02, 0.12), (cx, -0.02, 0.20), 0.088, 0.085, GO, shin_b)
        # Bắp chân & giáp ống đồng vàng phía trước
        mb.add_lofted_rings([
            make_oct_ring(cx, -0.02, 0.18, 0.082, 0.088, 0.36),
            make_oct_ring(cx, -0.01, 0.42, 0.105, 0.112, 0.36),
            make_oct_ring(cx, -0.02, 0.62, 0.098, 0.105, 0.36),
        ], BO, shin_b)
        mb.add_tapered_prism((cx, -0.105, 0.22), (cx, -0.11, 0.60), 0.13, 0.05, 0.16, 0.05, GO, shin_b)
        mb.add_gem((cx, -0.14, 0.62), (0.14, 0.08, 0.15), GO, shin_b)
        mb.add_gem((cx, -0.16, 0.62), (0.06, 0.05, 0.08), GEM, shin_b)
        # Đùi trên
        mb.add_lofted_rings([
            make_oct_ring(cx, -0.02, 0.62, 0.100, 0.108, 0.36),
            make_oct_ring(cx, -0.01, 0.90, 0.122, 0.126, 0.36),
            make_oct_ring(cx, 0.00, 1.16, 0.128, 0.130, 0.36),
        ], BO, thigh_b)

    # 2. Hông, Khố Shendyt sọc hoàng gia & tà yếm dài phía trước (Pelvis)
    mb.add_lofted_rings([
        make_oct_ring(0.0, 0.00, 0.90, 0.34, 0.24, 0.28),
        make_oct_ring(0.0, 0.00, 1.12, 0.31, 0.22, 0.30),
        make_oct_ring(0.0, 0.00, 1.28, 0.27, 0.20, 0.32),
    ], NE, "Pelvis")
    # Thắt lưng vàng chạm ngọc bọ hung
    mb.add_lofted_rings([
        make_oct_ring(0.0, 0.00, 1.26, 0.285, 0.215, 0.32),
        make_oct_ring(0.0, 0.00, 1.40, 0.275, 0.205, 0.32),
    ], GO, "Pelvis")
    mb.add_gem((0.0, -0.22, 1.33), (0.14, 0.07, 0.14), GEM, "Pelvis")
    # Tà khố nghi lễ dài buông rủ mặt trước
    mb.add_tapered_prism((0.0, -0.24, 0.48), (0.0, -0.21, 1.30), 0.24, 0.05, 0.18, 0.06, GO, "Pelvis")
    mb.add_tapered_prism((0.0, -0.25, 0.52), (0.0, -0.22, 1.28), 0.17, 0.06, 0.12, 0.07, NE, "Pelvis")

    # 3. Bụng & Lồng Ngực V-taper (Spine & Chest)
    mb.add_lofted_rings([
        make_oct_ring(0.0, 0.00, 1.38, 0.23, 0.17, 0.35),
        make_oct_ring(0.0, 0.00, 1.60, 0.24, 0.17, 0.36),
        make_oct_ring(0.0, 0.00, 1.78, 0.28, 0.18, 0.38),
    ], BO, "Spine")
    mb.add_lofted_rings([
        make_oct_ring(0.0, 0.00, 1.76, 0.28, 0.18, 0.38),
        make_oct_ring(0.0, -0.01, 2.02, 0.38, 0.22, 0.38),
        make_oct_ring(0.0, 0.00, 2.24, 0.40, 0.21, 0.40),
        make_oct_ring(0.0, 0.01, 2.32, 0.20, 0.15, 0.38),
    ], BO, "Chest")
    # Giáp xương ức & nẹp vai vàng + Vòng cổ Usekh 3 tầng
    for sx in (-1.0, 1.0):
        mb.add_box((sx * 0.15, -0.20, 2.00), (0.22, 0.06, 0.22), BDK, "Chest", (0.12, -sx * 0.08, sx * 0.16))
        mb.add_box((sx * 0.22, -0.17, 1.80), (0.18, 0.05, 0.10), GO, "Chest", (0.08, -sx * 0.18, sx * 0.14))
    for z0, z1, rx, ry, m_u in [
        (2.20, 2.30, 0.30, 0.23, GO),
        (2.11, 2.21, 0.35, 0.25, NE),
        (2.02, 2.12, 0.38, 0.27, GO),
    ]:
        mb.add_lofted_rings([
            make_oct_ring(0.0, 0.00, z0, rx, ry, 0.36),
            make_oct_ring(0.0, 0.00, z1, rx - 0.03, ry - 0.02, 0.36),
        ], m_u, "Chest")
    mb.add_gem((0.0, -0.27, 2.06), (0.13, 0.07, 0.16), GEM, "Chest")

    # 4. Cổ & Đầu Xác Ướp Vương Quyền + Mũ Nemes Cánh Rộng & Rắn Uraeus
    mb.add_lofted_rings([
        make_oct_ring(0.0, 0.01, 2.28, 0.14, 0.13, 0.36),
        make_oct_ring(0.0, 0.00, 2.50, 0.13, 0.125, 0.36),
    ], BO, "Neck")

    # Đầu lâu/khuôn mặt nghiêm nghị
    mb.add_lofted_rings([
        make_oct_ring(0.0, -0.02, 2.48, 0.13, 0.15, 0.32),
        make_oct_ring(0.0, -0.03, 2.66, 0.165, 0.185, 0.30),
        make_oct_ring(0.0, -0.03, 2.82, 0.175, 0.195, 0.30),
        make_oct_ring(0.0, -0.01, 2.94, 0.150, 0.170, 0.34),
    ], BO, "Head")
    # Sống mũi, hốc mắt & đôi mắt ngọc lam phát sáng rõ ra mặt trước + đường kẻ Horus vàng
    mb.add_box((0.0, -0.228, 2.685), (0.064, 0.062, 0.125), BDK, "Head", (0.16, 0.0, 0.0))
    for sx in (-1.0, 1.0):
        mb.add_gem((sx * 0.082, -0.226, 2.748), (0.068, 0.052, 0.036), EYE, "Head")
        mb.add_box((sx * 0.122, -0.205, 2.744), (0.068, 0.055, 0.018), GO, "Head", (0.05, 0.0, sx * 0.28))
        mb.add_box((sx * 0.085, -0.218, 2.785), (0.082, 0.055, 0.020), GO, "Head", (0.0, sx * 0.14, 0.0))
    # Chòm râu vàng Pharaoh cong thanh lịch
    mb.add_tapered_prism((0.0, -0.23, 2.24), (0.0, -0.185, 2.51), 0.075, 0.065, 0.048, 0.048, GO, "Head")
    mb.add_box((0.0, -0.238, 2.22), (0.088, 0.075, 0.05), GEM, "Head")

    # Vòm mũ Nemes sọc vàng/ngọc lam & 2 cánh quạt rộng hai bên đầu
    mb.add_lofted_rings([
        make_oct_ring(0.0, 0.02, 2.72, 0.22, 0.20, 0.30),
        make_oct_ring(0.0, 0.01, 2.88, 0.23, 0.21, 0.28),
        make_oct_ring(0.0, 0.01, 2.98, 0.19, 0.19, 0.32),
        make_oct_ring(0.0, 0.02, 3.04, 0.13, 0.14, 0.35),
    ], NE, "Head")
    mb.add_lofted_rings([
        make_oct_ring(0.0, -0.01, 2.81, 0.195, 0.205, 0.30),
        make_oct_ring(0.0, -0.01, 2.875, 0.190, 0.200, 0.30),
    ], GO, "Head")
    # Rắn thần Uraeus vàng & ngọc trên trán
    mb.add_cylinder_seg((0.0, -0.215, 2.84), (0.0, -0.235, 3.04), 0.028, 0.022, GO, "Head", segs=6)
    mb.add_box((0.0, -0.24, 3.04), (0.105, 0.036, 0.115), GO, "Head", (0.16, 0.0, 0.0))
    mb.add_cylinder_seg((0.0, -0.24, 3.09), (0.0, -0.275, 3.15), 0.024, 0.012, GO, "Head", segs=6)
    mb.add_gem((0.0, -0.258, 3.02), (0.052, 0.04, 0.065), GEM, "Head")

    for sx in (-1.0, 1.0):
        # Cánh mũ Nemes xòe rộng sang hai bên
        mb.add_lofted_rings([
            [(sx * 0.16, -0.04, 2.48), (sx * 0.36, 0.02, 2.52), (sx * 0.38, 0.16, 2.52), (sx * 0.16, 0.18, 2.48)],
            [(sx * 0.17, -0.08, 2.72), (sx * 0.50, -0.01, 2.74), (sx * 0.48, 0.17, 2.74), (sx * 0.17, 0.21, 2.72)],
            [(sx * 0.15, -0.08, 2.91), (sx * 0.38, -0.03, 2.91), (sx * 0.35, 0.15, 2.91), (sx * 0.15, 0.18, 2.91)],
        ], NE, "Head")
        # 2 dải Nemes rủ trước ngực + nẹp vàng
        mb.add_tapered_prism((sx * 0.22, -0.205, 2.02), (sx * 0.25, -0.145, 2.60), 0.12, 0.08, 0.16, 0.10, NE, "Chest")
        mb.add_box((sx * 0.22, -0.21, 1.99), (0.128, 0.09, 0.065), GO, "Chest")
    # Đuôi mũ Nemes sau gáy
    mb.add_tapered_prism((0.0, 0.19, 2.10), (0.0, 0.17, 2.72), 0.15, 0.09, 0.22, 0.10, NE, "Head")
    mb.add_box((0.0, 0.19, 2.07), (0.16, 0.10, 0.065), GO, "Head")

    # 5. Hai vai giáp cánh & hai cánh tay có xương khớp riêng
    # Tay trái (-X) buông oai vệ hơi chếch ra ngoài
    mb.add_gem((-0.44, 0.0, 2.22), (0.28, 0.24, 0.18), GO, "UpperArm_L", (0.0, -0.24, 0.0))
    mb.add_box((-0.51, 0.0, 2.275), (0.26, 0.21, 0.045), NE, "UpperArm_L", (0.0, -0.35, 0.0))
    mb.add_gem((-0.52, -0.05, 2.295), (0.08, 0.08, 0.05), GEM, "UpperArm_L")
    mb.add_cylinder_seg((-0.48, 0.0, 2.18), (-0.56, 0.0, 1.68), 0.092, 0.078, BO, "UpperArm_L")
    mb.add_cylinder_seg((-0.52, 0.0, 1.96), (-0.535, 0.0, 1.88), 0.098, 0.098, GO, "UpperArm_L")
    mb.add_gem((-0.56, 0.0, 1.68), (0.16, 0.16, 0.16), BO, "Forearm_L")
    mb.add_cylinder_seg((-0.56, 0.0, 1.68), (-0.58, -0.14, 1.24), 0.074, 0.060, BO, "Forearm_L")
    mb.add_cylinder_seg((-0.57, -0.07, 1.44), (-0.58, -0.13, 1.27), 0.076, 0.070, GO, "Forearm_L")
    mb.add_tapered_prism((-0.58, -0.14, 1.24), (-0.58, -0.22, 1.04), 0.10, 0.08, 0.09, 0.06, BO, "Hand_L")
    for fi in (-0.032, 0.0, 0.032):
        mb.add_cylinder_seg((-0.58 + fi, -0.21, 1.04), (-0.58 + fi * 1.1, -0.26, 0.94), 0.014, 0.006, GO, "Hand_L", segs=5)

    # Tay phải (+X) đưa ra trước giữ Vương Trượng Ankh Mặt Trời
    mb.add_gem((0.44, 0.0, 2.22), (0.28, 0.24, 0.18), GO, "UpperArm_R", (0.0, 0.24, 0.0))
    mb.add_box((0.51, 0.0, 2.275), (0.26, 0.21, 0.045), NE, "UpperArm_R", (0.0, 0.35, 0.0))
    mb.add_gem((0.52, -0.05, 2.295), (0.08, 0.08, 0.05), GEM, "UpperArm_R")
    mb.add_cylinder_seg((0.48, 0.0, 2.18), (0.58, -0.04, 1.70), 0.092, 0.078, BO, "UpperArm_R")
    mb.add_cylinder_seg((0.53, -0.02, 1.96), (0.545, -0.025, 1.88), 0.098, 0.098, GO, "UpperArm_R")
    mb.add_gem((0.58, -0.04, 1.70), (0.16, 0.16, 0.16), BO, "Forearm_R")
    mb.add_cylinder_seg((0.58, -0.04, 1.70), (0.62, -0.34, 1.56), 0.074, 0.060, BO, "Forearm_R")
    mb.add_cylinder_seg((0.60, -0.21, 1.62), (0.62, -0.33, 1.57), 0.076, 0.070, GO, "Forearm_R")
    mb.add_lofted_rings([
        make_oct_ring(0.64, -0.44, 1.48, 0.082, 0.088, 0.30),
        make_oct_ring(0.64, -0.44, 1.62, 0.082, 0.088, 0.30),
    ], BO, "Hand_R")

    # 6. Quyền trượng Hoàng Gia Ankh Mặt Trời (gắn xương Staff, con của Hand_R)
    sx, sy = 0.64, -0.44
    mb.add_cylinder_seg((sx, sy, 0.06), (sx, sy, 0.18), 0.068, 0.046, GO, "Staff")
    mb.add_cylinder_seg((sx, sy, 0.16), (sx, sy, 2.78), 0.042, 0.046, BDK, "Staff")
    for rz in (0.65, 1.25, 1.78, 2.38, 2.66):
        mb.add_cylinder_seg((sx, sy, rz), (sx, sy, rz + 0.075), 0.056, 0.056, GO, "Staff")
    # Đài hoa sen + cặp cánh chim ưng Horus bằng vàng + vòng Ankh ôm tinh thể ngọc lam
    mb.add_lofted_rings([
        make_oct_ring(sx, sy, 2.74, 0.052, 0.052, 0.35),
        make_oct_ring(sx, sy, 2.84, 0.105, 0.105, 0.35),
        make_oct_ring(sx, sy, 2.89, 0.072, 0.072, 0.35),
    ], GO, "Staff")
    for ws in (-1.0, 1.0):
        mb.add_box((sx + ws * 0.18, sy, 2.91), (0.28, 0.036, 0.085), GO, "Staff", (0.0, -ws * 0.24, 0.0))
        mb.add_box((sx + ws * 0.28, sy, 2.96), (0.20, 0.028, 0.055), GO, "Staff", (0.0, -ws * 0.40, 0.0))
    ankh_loop = [
        (sx - 0.04, sy, 2.92),
        (sx - 0.135, sy, 3.07),
        (sx - 0.085, sy, 3.21),
        (sx, sy, 3.26),
        (sx + 0.085, sy, 3.21),
        (sx + 0.135, sy, 3.07),
        (sx + 0.04, sy, 2.92),
    ]
    for ai in range(len(ankh_loop) - 1):
        mb.add_cylinder_seg(ankh_loop[ai], ankh_loop[ai + 1], 0.030, 0.030, GO, "Staff", segs=6)
    mb.add_gem((sx, sy, 3.09), (0.145, 0.11, 0.185), GEM, "Staff")


def populate_stage1_bandages(mb, slots):
    BA = slots["BANDAGE"]
    # Quấn dải băng xác ướp ôm sát cơ thể theo đường xiên chéo để lộ kẽ da cổ
    # Thân trên (Chest + Spine): các vòng xiên ôm sát ngực & eo
    torso_bands = [
        ("Chest", 1.84, 0.34, 0.195, (0.055, -0.045)),
        ("Chest", 1.94, 0.37, 0.208, (-0.055, 0.045)),
        ("Spine", 1.50, 0.248, 0.178, (0.045, -0.040)),
        ("Spine", 1.62, 0.255, 0.182, (-0.045, 0.040)),
        ("Spine", 1.72, 0.275, 0.188, (0.038, -0.035)),
    ]
    for bname, zc, rx, ry, (dz0, dz1) in torso_bands:
        mb.add_lofted_rings([
            make_oct_ring(0.0, 0.0, zc + dz0, rx, ry, 0.38),
            make_oct_ring(0.0, 0.0, zc + 0.052 + dz1, rx * 0.99, ry * 0.99, 0.38),
        ], BA, bname)

    # Đùi & cẳng chân quấn từng dải rời lộ khớp đầu gối & giáp vàng
    for sx, side in ((-1.0, "L"), (1.0, "R")):
        lx = sx * 0.20
        for zb, dz in ((0.70, 0.025), (0.83, -0.025)):
            mb.add_lofted_rings([
                make_oct_ring(lx, -0.015, zb, 0.122, 0.126, 0.36),
                make_oct_ring(lx, -0.015, zb + 0.055 + dz, 0.124, 0.128, 0.36),
            ], BA, "Thigh_" + side)
        for zb, dz in ((0.26, -0.02), (0.39, 0.02)):
            mb.add_lofted_rings([
                make_oct_ring(lx, -0.015, zb, 0.104, 0.110, 0.36),
                make_oct_ring(lx, -0.015, zb + 0.05 + dz, 0.106, 0.112, 0.36),
            ], BA, "Shin_" + side)

    # Băng quấn ôm sát cánh tay & cẳng tay
    mb.add_cylinder_seg((-0.495, 0.0, 2.07), (-0.535, 0.0, 1.82), 0.095, 0.088, BA, "UpperArm_L")
    mb.add_cylinder_seg((-0.562, -0.02, 1.62), (-0.574, -0.10, 1.40), 0.078, 0.068, BA, "Forearm_L")
    mb.add_cylinder_seg((0.495, -0.01, 2.07), (0.545, -0.03, 1.82), 0.095, 0.088, BA, "UpperArm_R")
    mb.add_cylinder_seg((0.584, -0.06, 1.66), (0.602, -0.22, 1.60), 0.078, 0.070, BA, "Forearm_R")

    # Dải băng quấn hàm dưới (giữ nguyên bên dưới đường mắt z < 2.66)
    mb.add_lofted_rings([
        make_oct_ring(0.0, -0.02, 2.49, 0.140, 0.160, 0.32),
        make_oct_ring(0.0, -0.025, 2.62, 0.168, 0.188, 0.32),
    ], BA, "Head")

    # Dải vải xác ướp rách tơi thuôn nhọn rủ từ khuỷu tay, hông & sau vai
    mb.add_tapered_prism((-0.61, 0.04, 1.15), (-0.56, 0.01, 1.66), 0.035, 0.020, 0.085, 0.025, BA, "Forearm_L")
    mb.add_tapered_prism((0.63, 0.00, 1.22), (0.58, -0.04, 1.68), 0.035, 0.020, 0.085, 0.025, BA, "Forearm_R")
    for sx in (-1.0, 1.0):
        mb.add_tapered_prism((sx * 0.32, 0.18, 0.56), (sx * 0.27, 0.14, 1.26), 0.045, 0.022, 0.105, 0.026, BA, "Pelvis")
        mb.add_tapered_prism((sx * 0.41, 0.24, 1.44), (sx * 0.33, 0.20, 2.16), 0.045, 0.022, 0.10, 0.026, BA, "Chest")


def populate_stage2_sun(mb, slots):
    SG, SC, GEM = slots["SUN_GOLD"], slots["SUN_CORE"], slots["GEM"]
    # 1. Đại Vòng Đĩa Mặt Trời Cổ Ngữ xoay sau lưng (xương SunDisk, tâm tại (0, 0.48, 2.28))
    cx, cy, cz = 0.0, 0.48, 2.28
    segs = 12
    r_in = 0.72
    r_out = 0.90
    for i in range(segs):
        a0 = i * (2.0 * math.pi / segs)
        a1 = (i + 1) * (2.0 * math.pi / segs)
        am = (a0 + a1) * 0.5
        px0, pz0 = cx + math.cos(a0) * ((r_in + r_out) * 0.5), cz + math.sin(a0) * ((r_in + r_out) * 0.5)
        px1, pz1 = cx + math.cos(a1) * ((r_in + r_out) * 0.5), cz + math.sin(a1) * ((r_in + r_out) * 0.5)
        mb.add_cylinder_seg((px0, cy, pz0), (px1, cy, pz1), 0.068, 0.068, SG, "SunDisk", segs=6)
        # 12 tia Mặt Trời nhọn tỏa ra ngoài + viên ngọc lam ở các hướng chính
        ray_len = 0.46 if (i % 3 == 0) else 0.30
        rx0, rz0 = cx + math.cos(am) * (r_out - 0.04), cz + math.sin(am) * (r_out - 0.04)
        rx1, rz1 = cx + math.cos(am) * (r_out + ray_len), cz + math.sin(am) * (r_out + ray_len)
        mb.add_tapered_prism((rx0, cy, rz0), (rx1, cy, rz1), 0.14 if (i % 3 == 0) else 0.09, 0.042, 0.02, 0.02, SC if (i % 3 == 0) else SG, "SunDisk")
        if i % 3 == 0:
            mb.add_gem((cx + math.cos(a0) * 0.81, cy - 0.02, cz + math.sin(a0) * 0.81), (0.11, 0.08, 0.11), GEM, "SunDisk")

    # Vòng ánh sáng Mặt Trời trong & mắt ngọc Mặt Trời sau lưng (không bệt trắng)
    r_inner = 0.44
    for i in range(8):
        a0 = i * (2.0 * math.pi / 8)
        a1 = (i + 1) * (2.0 * math.pi / 8)
        mb.add_cylinder_seg(
            (cx + math.cos(a0) * r_inner, cy + 0.01, cz + math.sin(a0) * r_inner),
            (cx + math.cos(a1) * r_inner, cy + 0.01, cz + math.sin(a1) * r_inner),
            0.032, 0.032, SC, "SunDisk", segs=5
        )
    mb.add_gem((cx, cy + 0.02, cz), (0.24, 0.09, 0.24), GEM, "SunDisk")

    # 2. Cặp Sừng Mặt Trời Hathor & Nhật Cầu vương miện trên đầu (Head bone)
    mb.add_gem((0.0, -0.05, 3.24), (0.18, 0.16, 0.18), SC, "Head")
    for sx in (-1.0, 1.0):
        mb.add_tapered_prism((sx * 0.11, -0.04, 2.98), (sx * 0.22, -0.06, 3.22), 0.055, 0.055, 0.045, 0.045, SG, "Head")
        mb.add_tapered_prism((sx * 0.22, -0.06, 3.22), (sx * 0.14, -0.05, 3.44), 0.045, 0.045, 0.018, 0.018, SG, "Head")

    # 3. Lõi Mặt Trời rực sáng giữa ngực & đôi Cánh Chim Ưng Hoàng Kim vươn cao sau vai (y = 0.24)
    mb.add_gem((0.0, -0.22, 1.98), (0.19, 0.09, 0.22), SC, "Chest")
    for sx in (-1.0, 1.0):
        mb.add_box((sx * 0.15, -0.19, 1.90), (0.16, 0.04, 0.036), SC, "Chest", (0.12, 0.0, sx * 0.35))
        # Cánh hoàng kim vươn chếch lên trời phía trước Đĩa Mặt Trời
        for wi, (ox, oz, col_s) in enumerate([
            (1.12, 2.86, SG),
            (0.98, 2.58, SC),
            (0.80, 2.28, SG),
        ]):
            mb.add_tapered_prism(
                (sx * 0.36, 0.20, 2.15 - wi * 0.08),
                (sx * ox, 0.25, oz),
                0.085, 0.045, 0.02, 0.02, col_s, "Chest"
            )

    # 4. Giáp năng lượng vai & Dải vầng sáng quanh đầu Quyền Trượng Ankh
    for sx, side in ((-1.0, "L"), (1.0, "R")):
        mb.add_tapered_prism((sx * 0.48, 0.0, 2.26), (sx * 0.68, 0.04, 2.48), 0.14, 0.12, 0.025, 0.03, SG, "UpperArm_" + side)

    # Hai vòng ánh sáng Mặt Trời giao nhau quanh đỉnh Quyền Trượng (Staff)
    sx, sy, sz = 0.64, -0.44, 3.09
    for ring_tilt in ((0.42, 0.25, 0.0), (-0.42, -0.25, 0.5)):
        rot_m = Euler(ring_tilt, "XYZ").to_matrix()
        r_ring = 0.26
        for i in range(8):
            a0 = i * (2.0 * math.pi / 8)
            a1 = (i + 1) * (2.0 * math.pi / 8)
            p0 = Vector((sx, sy, sz)) + rot_m @ Vector((math.cos(a0) * r_ring, math.sin(a0) * r_ring, 0.0))
            p1 = Vector((sx, sy, sz)) + rot_m @ Vector((math.cos(a1) * r_ring, math.sin(a1) * r_ring, 0.0))
            mb.add_cylinder_seg(p0, p1, 0.016, 0.016, SC, "Staff", segs=5)


def key_pose_world(arm_obj, rest_mats, bone_name, frame, euler_deg, loc=None):
    pb = arm_obj.pose.bones.get(bone_name)
    if pb is None:
        return
    pb.rotation_mode = "XYZ"
    r_mat = Euler([math.radians(a) for a in euler_deg], "XYZ").to_matrix()
    rm = rest_mats[bone_name]
    local_mat = rm.inverted() @ r_mat @ rm
    pb.rotation_euler = local_mat.to_euler("XYZ")
    pb.keyframe_insert("rotation_euler", frame=frame)
    if loc is not None:
        pb.location = Vector(loc)
        pb.keyframe_insert("location", frame=frame)


def reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.location = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def build_animations(arm_obj, rest_mats):
    arm_obj.animation_data_create()
    bpy.context.scene.render.fps = 24

    def record_clip(clip_name, end_frame, key_fn, sun_spin=True):
        reset_pose(arm_obj)
        act = bpy.data.actions.new(clip_name)
        act.use_fake_user = True
        arm_obj.animation_data.action = act

        # Khởi tạo keyframe frame 1 cho tất cả các xương để clip không bị thiếu channel
        key_fn(1)
        if sun_spin:
            key_pose_world(arm_obj, rest_mats, "SunDisk", 1, (0.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "SunDisk", end_frame, (0.0, 360.0 if end_frame >= 24 else 180.0, 0.0))

        # Lưu thêm NLA track tắt (muted) để bảo toàn tuyệt đối slot & keyframes khi export GLB
        tr = arm_obj.animation_data.nla_tracks.new()
        tr.name = clip_name
        st = tr.strips.new(clip_name, 1, act)
        st.frame_end = float(end_frame)
        tr.mute = True
        return act

    # Lưu chú thích quy ước xoay World Euler trong Blender (Z-up, mặt trước = -Y):
    # - X âm -> vươn ra phía trước (-Y) cho chân/tay buông xuôi; X dương -> nghiêng về trước (-Y) cho Spine/Chest/Head hướng lên (+Z)
    # - Y dương/âm -> nghiêng sang phải (+X) / trái (-X)
    # - Z dương -> xoay mặt sang trái (-X), Z âm -> xoay mặt sang phải (+X)

    def anim_idle(_f0):
        for f, pz, ch_x, arm_l, arm_r, hd_x in [
            (1, 0.0, 2.0, -5.0, -8.0, 2.0),
            (25, 0.05, 5.0, -10.0, -14.0, 5.0),
            (48, 0.0, 2.0, -5.0, -8.0, 2.0),
        ]:
            key_pose_world(arm_obj, rest_mats, "Pelvis", f, (0.0, 0.0, 0.0), (0.0, 0.0, pz))
            key_pose_world(arm_obj, rest_mats, "Chest", f, (ch_x, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Head", f, (hd_x, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (arm_l, -8.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (arm_r, 8.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Forearm_R", f, (-14.0, 0.0, 0.0))

    def anim_move(_f0):
        for f, pz, tl, tr, sl, sr, yaw in [
            (1, 0.0, -24.0, 18.0, 28.0, 8.0, -5.0),
            (7, 0.06, 0.0, -2.0, 6.0, 22.0, 0.0),
            (13, 0.0, 18.0, -24.0, 8.0, 28.0, 5.0),
            (19, 0.06, -2.0, 0.0, 22.0, 6.0, 0.0),
            (24, 0.0, -24.0, 18.0, 28.0, 8.0, -5.0),
        ]:
            key_pose_world(arm_obj, rest_mats, "Pelvis", f, (0.0, 0.0, yaw), (0.0, 0.0, pz))
            key_pose_world(arm_obj, rest_mats, "Chest", f, (6.0, 0.0, -yaw * 1.4))
            key_pose_world(arm_obj, rest_mats, "Thigh_L", f, (tl, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Shin_L", f, (sl, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Thigh_R", f, (tr, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Shin_R", f, (sr, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (tl * 0.45, -8.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (-14.0 + tr * 0.25, 6.0, 0.0))

    def anim_alert(_f0):
        for f, ch, ur, hr in [(1, 0.0, -10.0, 0.0), (8, -14.0, -75.0, -25.0), (20, 4.0, -18.0, 4.0)]:
            key_pose_world(arm_obj, rest_mats, "Chest", f, (ch, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Head", f, (ch * 0.8, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (ur, 22.0 if f == 8 else 8.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (hr, -25.0 if f == 8 else -8.0, 0.0))

    def anim_telegraph(_f0):
        for f, cz, chx, u_rx, u_lx in [(1, 0.0, 0.0, -10.0, -5.0), (10, -26.0, -12.0, -98.0, -36.0), (20, -30.0, -14.0, -108.0, -40.0)]:
            key_pose_world(arm_obj, rest_mats, "Chest", f, (chx, 0.0, cz))
            key_pose_world(arm_obj, rest_mats, "Head", f, (chx * 0.4, 0.0, -cz * 0.6))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (u_rx, 24.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Forearm_R", f, (-30.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (u_lx, -18.0, 0.0))

    def anim_attack(_f0):
        for f, chx, cz, urx, frx in [
            (1, -14.0, -24.0, -105.0, -28.0),
            (6, 26.0, 12.0, 12.0, 14.0),
            (11, 22.0, 10.0, 8.0, 10.0),
            (16, 4.0, 0.0, -12.0, -12.0),
        ]:
            key_pose_world(arm_obj, rest_mats, "Chest", f, (chx, 0.0, cz))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (urx, 12.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Forearm_R", f, (frx, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (-18.0, -14.0, 0.0))

    def anim_attack_cast(_f0):
        for f, chx, urx, ulx, frx in [
            (1, 0.0, -15.0, -10.0, -12.0),
            (7, -12.0, -78.0, -68.0, -18.0),
            (12, 16.0, -56.0, -58.0, 12.0),
            (18, 2.0, -15.0, -10.0, -10.0),
        ]:
            key_pose_world(arm_obj, rest_mats, "Chest", f, (chx, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (urx, 16.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (ulx, -16.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Forearm_R", f, (frx, 0.0, 0.0))

    def anim_attack_sweep(_f0):
        for f, cz, urx, urz in [
            (1, -38.0, -48.0, -40.0),
            (8, 36.0, -52.0, 46.0),
            (18, 0.0, -12.0, 0.0),
        ]:
            key_pose_world(arm_obj, rest_mats, "Chest", f, (12.0, 0.0, cz))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (urx, 38.0, urz))
            key_pose_world(arm_obj, rest_mats, "Staff", f, (25.0, 0.0, 0.0))

    def anim_channel_shield(_f0):
        for f, pz, urx in [(1, 0.22, -56.0), (16, 0.34, -64.0), (32, 0.22, -56.0)]:
            key_pose_world(arm_obj, rest_mats, "Pelvis", f, (0.0, 0.0, 0.0), (0.0, 0.0, pz))
            key_pose_world(arm_obj, rest_mats, "Chest", f, (-10.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Head", f, (-14.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (urx, -42.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (urx, 42.0, 0.0))

    def anim_hurt(_f0):
        for f, chx, hx in [(1, 0.0, 0.0), (4, -18.0, -22.0), (10, 0.0, 0.0)]:
            key_pose_world(arm_obj, rest_mats, "Chest", f, (chx, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Head", f, (hx, 0.0, 0.0))

    def anim_stun(_f0):
        for f, chx, hz in [(1, 24.0, -14.0), (14, 28.0, 14.0), (28, 24.0, -14.0)]:
            key_pose_world(arm_obj, rest_mats, "Chest", f, (chx, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Head", f, (18.0, hz * 0.6, hz))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (16.0, -12.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (18.0, 12.0, 0.0))

    def anim_transform_stage2(_f0):
        # Co rút ôm ngực rồi bùng nổ thăng hoa bay lơ lửng +0.55m với dáng chân thần linh
        for f, pz, chx, hx, u_y, th_l, sh_l in [
            (1, 0.0, 18.0, 15.0, 0.0, 0.0, 0.0),
            (12, -0.18, 28.0, 22.0, -15.0, -25.0, 48.0),
            (22, 0.54, -18.0, -22.0, 44.0, -16.0, 34.0),
            (36, 0.48, -4.0, 4.0, 28.0, -14.0, 30.0),
        ]:
            key_pose_world(arm_obj, rest_mats, "Pelvis", f, (0.0, 0.0, 0.0), (0.0, 0.0, pz))
            key_pose_world(arm_obj, rest_mats, "Chest", f, (chx, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Head", f, (hx, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Thigh_L", f, (th_l, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Shin_L", f, (sh_l, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Thigh_R", f, (th_l * 0.4, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Shin_R", f, (sh_l * 0.4, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (-38.0 if f >= 20 else -20.0, -u_y, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (-38.0 if f >= 20 else -20.0, u_y, 0.0))

    def anim_idle_stage2(_f0):
        for f, pz, ch_x, ul, ur in [(1, 0.46, 3.0, -16.0, -18.0), (25, 0.56, 6.0, -22.0, -24.0), (48, 0.46, 3.0, -16.0, -18.0)]:
            key_pose_world(arm_obj, rest_mats, "Pelvis", f, (0.0, 0.0, 0.0), (0.0, 0.0, pz))
            key_pose_world(arm_obj, rest_mats, "Chest", f, (ch_x, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Head", f, (ch_x, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Thigh_L", f, (-14.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Shin_L", f, (28.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Thigh_R", f, (6.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Shin_R", f, (10.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (ul, -18.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (ur, 18.0, 0.0))

    def anim_move_stage2(_f0):
        for f, pz in [(1, 0.48), (13, 0.56), (24, 0.48)]:
            key_pose_world(arm_obj, rest_mats, "Pelvis", f, (4.0, 0.0, 0.0), (0.0, 0.0, pz))
            key_pose_world(arm_obj, rest_mats, "Chest", f, (14.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Head", f, (-8.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Thigh_L", f, (18.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Shin_L", f, (24.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Thigh_R", f, (10.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Shin_R", f, (16.0, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_L", f, (18.0, -22.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (-26.0, 20.0, 0.0))

    def anim_faint(_f0):
        # Gục xuống quỳ/nằm ngã gục
        for f, pz, px, chx, th_x, sh_x in [
            (1, 0.0, 0.0, 0.0, 0.0, 0.0),
            (12, -0.45, 22.0, 30.0, -55.0, 105.0),
            (28, -0.82, 72.0, 28.0, -20.0, 45.0),
        ]:
            key_pose_world(arm_obj, rest_mats, "Pelvis", f, (px, 0.0, 0.0), (0.0, 0.0, pz))
            key_pose_world(arm_obj, rest_mats, "Chest", f, (chx, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Thigh_L", f, (th_x, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Shin_L", f, (sh_x, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Thigh_R", f, (th_x, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "Shin_R", f, (sh_x, 0.0, 0.0))
            key_pose_world(arm_obj, rest_mats, "UpperArm_R", f, (-32.0 if f > 10 else 0.0, 35.0, 0.0))

    clips = [
        ("Idle", 48, anim_idle, True),
        ("Move", 24, anim_move, True),
        ("Alert", 20, anim_alert, True),
        ("Telegraph", 20, anim_telegraph, True),
        ("Attack", 16, anim_attack, True),
        ("Attack_Cast", 18, anim_attack_cast, True),
        ("Attack_Sweep", 18, anim_attack_sweep, True),
        ("Channel_Shield", 32, anim_channel_shield, True),
        ("Hurt", 10, anim_hurt, False),
        ("Stun", 28, anim_stun, False),
        ("Transform_Stage2", 36, anim_transform_stage2, True),
        ("Idle_Stage2", 48, anim_idle_stage2, True),
        ("Move_Stage2", 24, anim_move_stage2, True),
        ("Faint", 28, anim_faint, False),
    ]
    idle_act = None
    for cname, ef, fn, spin in clips:
        a = record_clip(cname, ef, fn, spin)
        if cname == "Idle":
            idle_act = a

    reset_pose(arm_obj)
    arm_obj.animation_data.action = idle_act
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = 48
    bpy.context.scene.frame_set(1)


def build_pharaoh_khafra():
    band_p, body_p, nemes_p = ensure_textures()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    # Tạo bộ vật liệu PBR stylized sắc nét (GL Compatibility friendly)
    m_body = make_tex_mat("mat_pharaoh_body", body_p, roughness=0.46, metallic=0.18, tint=(0.24, 0.19, 0.22, 1.0))
    m_body_dk = make_tex_mat("mat_pharaoh_armor_dark", body_p, roughness=0.58, metallic=0.28, tint=(0.14, 0.11, 0.14, 1.0))
    m_gold = make_solid_mat("mat_pharaoh_gold", (0.96, 0.76, 0.24, 1.0), roughness=0.25, metallic=0.84, emit_col=(0.95, 0.72, 0.18, 1.0), emit_energy=0.10)
    m_nemes = make_tex_mat("mat_pharaoh_nemes", nemes_p, roughness=0.48, metallic=0.22, tint=(0.90, 0.80, 0.42, 1.0))
    m_bandage = make_tex_mat("mat_pharaoh_bandage", band_p, roughness=0.88, metallic=0.0, tint=(0.86, 0.78, 0.58, 1.0))
    m_gem = make_solid_mat("mat_pharaoh_gem", (0.16, 0.88, 0.82, 1.0), roughness=0.16, metallic=0.10, emit_col=(0.18, 0.86, 0.80, 1.0), emit_energy=0.95)
    m_eye = make_solid_mat("mat_pharaoh_eye", (0.24, 0.96, 0.92, 1.0), roughness=0.12, metallic=0.05, emit_col=(0.24, 0.96, 0.92, 1.0), emit_energy=1.85)
    m_sun_gold = make_solid_mat("mat_pharaoh_sun_gold", (1.0, 0.78, 0.24, 1.0), roughness=0.22, metallic=0.88, emit_col=(0.98, 0.72, 0.18, 1.0), emit_energy=0.25)
    m_sun_core = make_solid_mat("mat_pharaoh_sun_core", (1.0, 0.64, 0.14, 1.0), roughness=0.18, metallic=0.18, emit_col=(1.0, 0.62, 0.12, 1.0), emit_energy=1.15)

    arm_obj, rest_mats = build_armature(col)

    # 1. Body_Base (khung thân chính dùng cho cả 2 Giai Đoạn)
    base_mats = [m_body, m_body_dk, m_gold, m_nemes, m_gem, m_eye]
    base_slots = {"BODY": 0, "BODY_DK": 1, "GOLD": 2, "NEMES": 3, "GEM": 4, "EYE": 5}
    mb_base = SkinnedMeshBuilder("Body_Base", base_mats, nemes_slot=3)
    populate_body_base(mb_base, base_slots)
    obj_base = mb_base.finalize_object(arm_obj, col)

    # 2. Stage1_Bandages (lớp băng xác ướp cổ - bật GĐ1, xé ẩn ở GĐ2)
    mb_band = SkinnedMeshBuilder("Stage1_Bandages", [m_bandage], nemes_slot=-1)
    populate_stage1_bandages(mb_band, {"BANDAGE": 0})
    obj_band = mb_band.finalize_object(arm_obj, col)

    # 3. Stage2_SunAscended (hào quang Đĩa Mặt Trời, sừng & cánh vàng - bật GĐ2)
    sun_mats = [m_sun_gold, m_sun_core, m_gem]
    mb_sun = SkinnedMeshBuilder("Stage2_SunAscended", sun_mats, nemes_slot=-1)
    populate_stage2_sun(mb_sun, {"SUN_GOLD": 0, "SUN_CORE": 1, "GEM": 2})
    obj_sun = mb_sun.finalize_object(arm_obj, col)

    build_animations(arm_obj, rest_mats)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "pharaoh_khafra.blend"))
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "pharaoh_khafra.glb"),
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_anim_slide_to_zero=True,
    )
    print(
        f"DONE pharaoh_khafra: Base={len(obj_base.data.polygons)}p, "
        f"Bandage={len(obj_band.data.polygons)}p, Sun={len(obj_sun.data.polygons)}p"
    )


if __name__ == "__main__":
    if "--textures" in sys.argv or not HAS_BPY:
        generate_textures()
    else:
        build_pharaoh_khafra()
