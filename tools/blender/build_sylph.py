# Dựng model tinh linh gió Sylph (Blender, chạy: python build_sylph.py <out.glb> [out.blend])
# Thiếu nữ tí hon kiểu anime: đầu to, mắt to xanh lá (một mắt nháy), tóc vàng chanh dựng ngược lòa xòa,
# váy quây xanh lá xòe bèo, chân tay thon (skin modifier + subdivision), 4 cánh dài thuôn.
# Hướng: nhân vật nhìn về -Y Blender (= +Z Godot sau khi xuất glTF), chân ở z = 0, cao ~1,28 m.
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix

OUT = sys.argv[-2] if sys.argv[-1].endswith('.blend') else sys.argv[-1]
OUT_BLEND = sys.argv[-1] if sys.argv[-1].endswith('.blend') else None

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def lin(c):
    # màu chọn theo sRGB → Base Color của Blender là tuyến tính
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def mat(name, rgb, rough=0.6, emit=0.0, metal=0.0):
    rgb = lin(rgb)
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*rgb, 1.0)
        b.inputs["Emission Strength"].default_value = emit
    return m


M = {
    "skin": mat("Skin", (0.96, 0.80, 0.70), 0.55),
    "hair": mat("Hair", (0.72, 0.84, 0.30), 0.55, 0.0),
    "hair_tip": mat("HairTip", (0.92, 0.98, 0.50), 0.45, 0.25),
    "dress": mat("Dress", (0.40, 0.74, 0.32), 0.6),
    "dress2": mat("DressLight", (0.62, 0.88, 0.48), 0.6),
    "white": mat("EyeWhite", (0.98, 0.98, 0.96), 0.3),
    "iris": mat("Iris", (0.10, 0.62, 0.30), 0.25, 0.2),
    "pupil": mat("Pupil", (0.03, 0.12, 0.06), 0.3),
    "shine": mat("EyeShine", (1, 1, 1), 0.1, 1.0),
    "lash": mat("Lash", (0.12, 0.16, 0.08), 0.5),
    "brow": mat("Brow", (0.52, 0.62, 0.20), 0.6),
    "blush": mat("Blush", (1.0, 0.55, 0.55), 0.6),
    "mouth": mat("Mouth", (0.62, 0.22, 0.24), 0.5),
    "wing": mat("Wing", (0.6, 1.0, 0.65), 0.2, 0.5),
}


def link(obj):
    scene.collection.objects.link(obj)
    return obj


def new_obj(name, bm, material=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    link(o)
    if material:
        o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def subsurf(o, lv=2):
    md = o.modifiers.new("Sub", 'SUBSURF')
    md.levels = lv
    md.render_levels = lv


def apply_all(o):
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    for md in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=md.name)
    o.select_set(False)


def ellipsoid(name, center, radii, material, seg=24, rings=14, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=Vector(radii), verts=bm.verts)
    bmesh.ops.rotate(bm, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(rot[0], 3, 'X') @ Matrix.Rotation(rot[1], 3, 'Y') @ Matrix.Rotation(rot[2], 3, 'Z'), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return new_obj(name, bm, material)


def tube(name, pts, r0, r1, material, sides=8, flat=1.0):
    """Ống thuôn dọc theo polyline pts (r0 ở gốc → r1 ở ngọn, r1=0 = nhọn)."""
    bm = bmesh.new()
    rings = []
    n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p)
        d = (Vector(pts[min(i + 1, n - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
        a = d.cross(up).normalized()
        b = d.cross(a).normalized()
        t = i / (n - 1)
        r = r0 + (r1 - r0) * (t ** 0.9)
        ring = []
        if r < 1e-4:
            ring = [bm.verts.new(p)]
        else:
            for k in range(sides):
                ang = 2 * math.pi * k / sides
                ring.append(bm.verts.new(p + a * math.cos(ang) * r + b * math.sin(ang) * r * flat))
        rings.append(ring)
    for i in range(n - 1):
        A, B = rings[i], rings[i + 1]
        for k in range(len(A)):
            if len(B) == 1:
                bm.faces.new((A[k], A[(k + 1) % len(A)], B[0]))
            else:
                bm.faces.new((A[k], A[(k + 1) % len(A)], B[(k + 1) % len(B)], B[k]))
    if len(rings[0]) > 2:
        bm.faces.new(list(reversed(rings[0])))
    return new_obj(name, bm, material)


def bez(p0, p1, p2, steps=7):
    out = []
    for i in range(steps):
        t = i / (steps - 1)
        out.append(tuple((1 - t) ** 2 * Vector(p0) + 2 * (1 - t) * t * Vector(p1) + t * t * Vector(p2)))
    return out


def join(objs, name):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = name
    objs[0].data.name = name
    return objs[0]


# ------------------------------------------------------------------ thân (skin modifier)
V = {
    "pelvis": ((0, 0, 0.60), 0.072), "waist": ((0, 0.005, 0.70), 0.056), "chest": ((0, 0, 0.80), 0.068),
    "neck": ((0, 0, 0.905), 0.03), "neck2": ((0, 0, 0.95), 0.028),
    "shR": ((0.082, 0, 0.865), 0.033), "elR": ((0.15, 0.02, 0.76), 0.024), "wrR": ((0.205, -0.02, 0.665), 0.019), "haR": ((0.225, -0.035, 0.625), 0.023),
    "shL": ((-0.082, 0, 0.865), 0.033), "elL": ((-0.15, 0.02, 0.76), 0.024), "wrL": ((-0.205, -0.02, 0.665), 0.019), "haL": ((-0.225, -0.035, 0.625), 0.023),
    "hipR": ((0.045, 0, 0.58), 0.05), "knR": ((0.05, -0.04, 0.35), 0.036), "anR": ((0.045, 0.02, 0.11), 0.022), "toR": ((0.045, 0.0, 0.02), 0.012),
    "hipL": ((-0.045, 0, 0.58), 0.05), "knL": ((-0.05, -0.06, 0.37), 0.036), "anL": ((-0.05, 0.08, 0.17), 0.022), "toL": ((-0.05, 0.10, 0.08), 0.012),
}
E = [("pelvis", "waist"), ("waist", "chest"), ("chest", "neck"), ("neck", "neck2"),
     ("chest", "shR"), ("shR", "elR"), ("elR", "wrR"), ("wrR", "haR"),
     ("chest", "shL"), ("shL", "elL"), ("elL", "wrL"), ("wrL", "haL"),
     ("pelvis", "hipR"), ("hipR", "knR"), ("knR", "anR"), ("anR", "toR"),
     ("pelvis", "hipL"), ("hipL", "knL"), ("knL", "anL"), ("anL", "toL")]
names = list(V.keys())
me = bpy.data.meshes.new("Body")
me.from_pydata([V[k][0] for k in names], [(names.index(a), names.index(b)) for a, b in E], [])
body = bpy.data.objects.new("Body", me)
link(body)
skin = body.modifiers.new("Skin", 'SKIN')
skin.use_smooth_shade = True
for i, k in enumerate(names):
    r = V[k][1]
    body.data.skin_vertices[0].data[i].radius = (r, r)
body.data.skin_vertices[0].data[names.index("pelvis")].use_root = True
subsurf(body, 2)
body.data.materials.append(M["skin"])
apply_all(body)
for p in body.data.polygons:
    p.use_smooth = True

# ------------------------------------------------------------------ đầu + mặt
HC = Vector((0, 0, 1.10))
head = ellipsoid("Head", HC, (0.165, 0.155, 0.168), M["skin"], 32, 18)
# cằm nhọn nhẹ kiểu anime: kéo đỉnh dưới ra trước
for v in head.data.vertices:
    lz = v.co.z - HC.z
    if lz < -0.06:
        v.co.y -= (-0.06 - lz) * 0.35
        k = 1.0 - min((-0.06 - lz) / 0.11, 1.0) * 0.22
        v.co.x *= k
parts = [head]
FY = -0.150  # mặt trước
# hai mắt to mở: lòng trắng – tròng – con ngươi – 2 đốm sáng – lông mi
ex = 0.062
for sx in (1, -1):
    x = ex * sx
    parts.append(ellipsoid("EyeW", (x, FY + 0.006, 1.088), (0.040, 0.012, 0.052), M["white"], 20, 10))
    parts.append(ellipsoid("Iris", (x, FY - 0.004, 1.083), (0.030, 0.008, 0.042), M["iris"], 20, 10))
    parts.append(ellipsoid("Pupil", (x, FY - 0.009, 1.080), (0.014, 0.005, 0.022), M["pupil"], 14, 8))
    parts.append(ellipsoid("Shine", (x + 0.012, FY - 0.013, 1.101), (0.008, 0.003, 0.010), M["shine"], 10, 6))
    parts.append(ellipsoid("Shine2", (x - 0.010, FY - 0.012, 1.066), (0.004, 0.002, 0.005), M["shine"], 8, 4))
    parts.append(tube("Lash", bez((x - 0.045 * sx, FY + 0.004, 1.115), (x, FY - 0.016, 1.15), (x + 0.047 * sx, FY + 0.006, 1.12)), 0.006, 0.003, M["lash"], 6))
# lông mày mảnh
parts.append(tube("BrowL", bez((ex - 0.028, FY + 0.010, 1.150), (ex, FY + 0.0, 1.158), (ex + 0.03, FY + 0.010, 1.150)), 0.0028, 0.0015, M["brow"], 5))
parts.append(tube("BrowR", bez((-ex + 0.03, FY + 0.010, 1.150), (-ex, FY + 0.0, 1.158), (-ex - 0.028, FY + 0.010, 1.150)), 0.0028, 0.0015, M["brow"], 5))
# miệng cười nhẹ + má hồng
parts.append(tube("Mouth", bez((-0.018, FY + 0.014, 1.022), (0.0, FY + 0.006, 1.010), (0.018, FY + 0.014, 1.022)), 0.0045, 0.003, M["mouth"], 6))
parts.append(ellipsoid("BlushL", (0.088, FY + 0.03, 1.040), (0.026, 0.006, 0.013), M["blush"], 12, 6, rot=(0, 0, -0.35)))
parts.append(ellipsoid("BlushR", (-0.088, FY + 0.03, 1.040), (0.026, 0.006, 0.013), M["blush"], 12, 6, rot=(0, 0, 0.35)))
# tai nhọn nhỏ (tinh linh)
parts.append(tube("EarL", bez((0.150, 0.01, 1.10), (0.175, 0.02, 1.115), (0.195, 0.035, 1.14)), 0.022, 0.0, M["skin"], 6, 0.5))
parts.append(tube("EarR", bez((-0.150, 0.01, 1.10), (-0.175, 0.02, 1.115), (-0.195, 0.035, 1.14)), 0.022, 0.0, M["skin"], 6, 0.5))

body = join([body] + parts, "Body")

# ------------------------------------------------------------------ tóc
hair_parts = []
cap = ellipsoid("HairCap", (0, 0.012, 1.128), (0.178, 0.172, 0.168), M["hair"], 32, 18)
bm = bmesh.new()
bm.from_mesh(cap.data)
kill = [v for v in bm.verts if (v.co.y < -0.06 and v.co.z < 1.175) or v.co.z < 1.01 or (v.co.y < 0.03 and v.co.z < 1.06)]
bmesh.ops.delete(bm, geom=kill, context='VERTS')
bm.to_mesh(cap.data)
bm.free()
sol = cap.modifiers.new("Solid", 'SOLIDIFY')
sol.thickness = 0.012
subsurf(cap, 1)
apply_all(cap)
hair_parts.append(cap)


def cubic(p0, p1, p2, p3, steps=9):
    out = []
    for i in range(steps):
        t = i / (steps - 1)
        u = 1 - t
        out.append(tuple(u ** 3 * Vector(p0) + 3 * u * u * t * Vector(p1) + 3 * u * t * t * Vector(p2) + t ** 3 * Vector(p3)))
    return out


def lock(root, mid1, mid2, tip, width, flat=0.42, mat_key="hair"):
    """Lọn tóc dẹt to bản, cong mềm theo 4 điểm, thuôn nhọn ở ngọn."""
    hair_parts.append(tube("Lock", cubic(root, mid1, mid2, tip, 10), width, 0.0, M[mat_key], 8, flat))


HCx = Vector((0, 0.01, 1.13))


def on_head(theta, phi, rr=0.165):
    """Điểm trên chỏm tóc: theta = góc quanh trục đứng (0 = sau gáy, ±90° = 2 bên), phi = độ cao (0 xích đạo → 90 đỉnh)."""
    t, f = math.radians(theta), math.radians(phi)
    return HCx + Vector((math.sin(t) * math.cos(f) * rr, math.cos(t) * math.cos(f) * rr, math.sin(f) * rr))


def outward(theta, phi, k=1.0):
    t, f = math.radians(theta), math.radians(phi)
    return Vector((math.sin(t) * math.cos(f), math.cos(t) * math.cos(f), math.sin(f))) * k


# 1) chùm dựng ngược như ngọn lửa: mọc từ đỉnh, vuốt ra sau và xòe ra 2 bên, ngọn hất cong lên (giống tranh)
crown = [(-115, 40, 0.20, 0.060), (-80, 52, 0.24, 0.068), (-45, 62, 0.27, 0.072), (-15, 70, 0.30, 0.075),
         (15, 70, 0.30, 0.075), (45, 62, 0.27, 0.072), (80, 52, 0.24, 0.068), (115, 40, 0.20, 0.060),
         (0, 50, 0.25, 0.07), (-150, 30, 0.16, 0.055), (150, 30, 0.16, 0.055), (180, 62, 0.22, 0.065)]
back = Vector((0, 1, 0))
upv = Vector((0, 0, 1))
for th, ph, ln, w in crown:
    r = on_head(th, ph, 0.15)
    o = outward(th, 0)
    m1 = r + upv * ln * 0.25 + o * ln * 0.12 + back * ln * 0.08
    m2 = r + upv * ln * 0.45 + o * ln * 0.40 + back * ln * 0.35
    tip = r + upv * ln * 0.80 + o * ln * 0.62 + back * ln * 0.50
    lock(r, m1, m2, tip, w, 0.36)
# 2) lớp sau gáy: lọn rủ xuống rồi vểnh ngọn ra ngoài
for th in (-60, -30, 0, 30, 60):
    r = on_head(th, 15, 0.16)
    o = outward(th, 0)
    lock(r, r + o * 0.06 + Vector((0, 0, -0.03)), r + o * 0.10 + Vector((0, 0, -0.09)), r + o * 0.17 + Vector((0, 0, -0.12)), 0.05)
# 3) mái chéo lệch một bên che trán, ngọn cong vào trong
for x0, x1, w in [(-0.10, 0.02, 0.045), (-0.04, 0.07, 0.048), (0.03, 0.115, 0.045), (0.09, 0.14, 0.038)]:
    r = Vector((x0 * 0.6, -0.11, 1.255))
    lock(r, Vector((x0 * 0.9, -0.16, 1.24)), Vector(((x0 + x1) * 0.55, -0.185, 1.19)), Vector((x1, -0.175, 1.135)), w, 0.35)
# 4) 2 lọn mai ôm má, ngọn hơi cong ra
for sx in (1, -1):
    r = Vector((0.13 * sx, -0.07, 1.20))
    lock(r, Vector((0.16 * sx, -0.10, 1.13)), Vector((0.155 * sx, -0.105, 1.05)), Vector((0.175 * sx, -0.08, 0.985)), 0.04, 0.38)
    r = Vector((0.15 * sx, 0.02, 1.18))
    lock(r, Vector((0.19 * sx, 0.0, 1.12)), Vector((0.19 * sx, 0.02, 1.05)), Vector((0.22 * sx, 0.05, 1.01)), 0.042, 0.4)
hair = join(hair_parts, "Hair")

# ------------------------------------------------------------------ váy quây xòe bèo
def lathe(name, profile, seg, material, wave_amp=0.0, wave_n=0, wave_z=0.0, phase=0.0):
    """Xoay profile [(r, z)] quanh trục Z; mép dưới (điểm cuối) gợn sóng bèo."""
    bm = bmesh.new()
    rings = []
    for j, (r, z) in enumerate(profile):
        ring = []
        t = j / (len(profile) - 1)
        for k in range(seg):
            a = 2 * math.pi * k / seg
            w = math.sin(a * wave_n + phase) * t ** 2
            rr = r * (1 + wave_amp * w)
            zz = z + wave_z * w
            ring.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr * 0.92, zz)))
        rings.append(ring)
    for j in range(len(rings) - 1):
        for k in range(seg):
            bm.faces.new((rings[j][k], rings[j][(k + 1) % seg], rings[j + 1][(k + 1) % seg], rings[j + 1][k]))
    o = new_obj(name, bm, material)
    sol = o.modifiers.new("Solid", 'SOLIDIFY')
    sol.thickness = 0.008
    subsurf(o, 1)
    apply_all(o)
    return o


bodice = lathe("Bodice", [(0.082, 0.885), (0.079, 0.84), (0.068, 0.77), (0.066, 0.72), (0.080, 0.68)], 28, M["dress"])
frill = lathe("Frill", [(0.084, 0.875), (0.094, 0.895), (0.100, 0.905)], 28, M["dress2"], 0.12, 9, 0.006)
skirt = lathe("Skirt", [(0.080, 0.69), (0.12, 0.64), (0.19, 0.56), (0.27, 0.48), (0.31, 0.44)], 40, M["dress"], 0.10, 7, 0.03)
skirt2 = lathe("Skirt2", [(0.085, 0.67), (0.14, 0.62), (0.22, 0.55), (0.29, 0.50), (0.33, 0.48)], 40, M["dress2"], 0.14, 6, 0.035, 0.6)
for o in (skirt, skirt2):   # váy bay xéo ra sau như đang bay
    for v in o.data.vertices:
        h = max(0.0, 0.70 - v.co.z)
        v.co.y += h * 0.35
        v.co.x += h * 0.08
dress = join([bodice, frill, skirt, skirt2], "Dress")

# ------------------------------------------------------------------ cánh (4 cánh thuôn dài, gốc ở lưng)
def wing(name, length, width, up, back, side):
    bm = bmesh.new()
    n = 16
    top, bot = [], []
    uvs = []
    for i in range(n + 1):
        t = i / n
        half = math.sin(math.pi * t ** 0.7) * width * 0.5 * (1 - t * 0.3)
        curve = math.sin(t * math.pi) * length * 0.07
        top.append(bm.verts.new((t * length, 0, curve + half)))
        bot.append(bm.verts.new((t * length, 0, curve - half * 0.65)))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for i in range(n):
        f = bm.faces.new((top[i], bot[i], bot[i + 1], top[i + 1]))
        t0, t1 = i / n, (i + 1) / n
        for loop, uv in zip(f.loops, [(t0, 0), (t0, 1), (t1, 1), (t1, 0)]):
            loop[uv_layer].uv = uv
    o = new_obj(name, bm, M["wing"])
    for p in o.data.polygons:
        p.use_smooth = False
    o.location = (0.0, 0.075, 0.84)
    o.rotation_euler = (math.radians(0), math.radians(-up), math.radians(back))
    if side < 0:
        o.scale = (-1, 1, 1)
        o.rotation_euler = (0, math.radians(up), math.radians(-back))
    return o


wings = [wing("WingUR", 0.95, 0.30, 30, 25, 1), wing("WingUL", 0.95, 0.30, 30, 25, -1),
         wing("WingLR", 0.62, 0.22, -12, 35, 1), wing("WingLL", 0.62, 0.22, -12, 35, -1)]

# ------------------------------------------------------------------ xuất
for o in bpy.data.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True, export_yup=True, use_selection=False)
if OUT_BLEND:
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
print("EXPORTED", OUT, {o.name: len(o.data.polygons) for o in bpy.data.objects})
