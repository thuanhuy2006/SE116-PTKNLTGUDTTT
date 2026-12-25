"""
Đấu trường Hộ Vệ (sân chung Chế độ Vô Tận) – mọi vật NGOÀI vùng đánh.
  blender -b -P build_guardian_arena.py [-- --blend <file.blend>] [-- --full <file.blend>]
Ra guardian_arena.glb (cùng thư mục, có .gdignore – Godot không tự nhập). Xong chạy tools/build_guardian_arena.gd để gộp
thành mesh + cảnh dùng trong game.
Tọa độ Blender: tâm sân = gốc, +Y = Bắc (xa camera, = -Z Godot), +X = Đông, 1 đơn vị = 1 m.
Quy tắc tầm nhìn (tự kiểm ở cuối, sai thì dừng): không vật nào trong bán kính R_FIGHT; không vòm / xà ngang nối hai trụ;
phía camera (|x| < R_FIGHT, nam mép sân – camera lệch thẳng về nam nên chỉ dải này che được sàn) khối đặc ≤ 1 m; riêng
hàng rào giáo (thanh mảnh, nhìn xuyên được) ≤ 1,5 m.
Viền phải đọc ngay là KHÔNG RA ĐƯỢC: bờ đá kín + rào giáo khắp vòng, 3 cổng (Bắc / Đông / Tây) hạ song kín, phía Nam không
có cổng; cách bờ đá ~3 m đất cỏ là con sông chảy ngang (Boss Hỏa Long: thành sông dung nham).
"""
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "mountain"))
import mountain_kit_utils as kit  # noqa: E402

TEX = os.path.join(HERE, "..", "..", "..", "..", "textures", "endless", "guardian_stone.png")
R_FIGHT = 18.0
FENCE_SOUTH_MAX = 1.5
RIVER_Y = -24.7          # tim sông (chảy Đông – Tây, phía Nam sân) – khớp RIVER_* trong tools/build_guardian_arena.gd
RIVER_HALF = 2.5
RIVER_DEPTH = 1.6
GATE_HALF = 2.2          # nửa bề rộng khoảng trống cổng
BRAZIERS = [             # (x, y, cao miệng chậu) – game đặt StylizedFire ở đây
    (4.9, 20.6, 2.0), (-4.9, 20.6, 2.0),
    (20.9, 5.0, 1.8), (-20.9, 5.0, 1.8), (20.9, -5.0, 1.8), (-20.9, -5.0, 1.8),
]
rng = random.Random(116)


def pol(az_deg: float, r: float, z: float = 0.0) -> Vector:
    """az 0 = Đông, 90 = Bắc."""
    a = math.radians(az_deg)
    return Vector((math.cos(a) * r, math.sin(a) * r, z))


def materials() -> dict:
    img = bpy.data.images.load(os.path.abspath(TEX))

    def textured(name, tint, rough=0.92):
        m = kit.make_solid_material(name, (*tint, 1.0), rough)
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs[7].default_value = (*tint, 1.0)
        nt.links.new(t.outputs["Color"], mix.inputs[6])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        return m
    return {
        "stone": textured("GuardianStone", (0.74, 0.71, 0.66)),
        "dark": textured("GuardianStoneDark", (0.36, 0.35, 0.36)),
        "worn": textured("GuardianStoneWorn", (0.52, 0.505, 0.49)),       # khán đài – tối hơn để tượng nổi lên
        "pale": textured("GuardianStonePale", (1.0, 0.97, 0.90)),         # tượng vũ khí
        "bronze": kit.make_solid_material("GuardianBronze", (0.42, 0.25, 0.085, 1), 0.5, 0.35),
        "cloth": kit.make_solid_material("GuardianCloth", (0.035, 0.145, 0.20, 1), 0.95),
        "wood": kit.make_solid_material("GuardianWood", (0.13, 0.075, 0.045, 1), 0.9),
        "iron": kit.make_solid_material("GuardianIron", (0.055, 0.06, 0.07, 1), 0.6, 0.3),
        "ground": kit.make_solid_material("GuardianGround", (0.15, 0.14, 0.07, 1), 1.0),
        "coal": kit.make_solid_material("GuardianCoal", (0.5, 0.12, 0.03, 1), 0.9, 0.0, (1.0, 0.28, 0.04, 1), 1.2),
        "grass": kit.make_solid_material("GuardianGrass", (0.16, 0.22, 0.07, 1), 1.0),
        "rune": kit.make_solid_material("GuardianRune", (0.12, 0.45, 0.42, 1), 0.6, 0.0, (0.25, 0.95, 0.85, 1), 1.6),
    }


class Group:
    """Gom khối thành 1 mesh, mỗi vật liệu 1 bề mặt."""

    def __init__(self, name, mats, keys):
        self.name, self.keys = name, keys
        self.mats = [mats[k] for k in keys]
        self.bm = bmesh.new()

    def i(self, k):
        return self.keys.index(k)

    def box(self, size, c, rot=(0, 0, 0), m="stone", bevel=0.05):
        return kit.add_box(self.bm, size, c, rot, bevel, self.i(m))

    def prism(self, sides, r0, r1, h, c, rot=(0, 0, 0), m="stone", bevel=0.0):
        return kit.add_prism(self.bm, sides, r0, r1, h, c, rot, bevel, self.i(m))

    def seg(self, a, b, r0, r1, sides=6, m="stone"):
        return kit.add_segment(self.bm, a, b, r0, r1, sides, self.i(m))

    def rock(self, rad, c, seed, m="stone"):
        return kit.add_faceted_rock(self.bm, rad, c, 1, 0.2, seed, True, self.i(m))

    def extrude(self, pts, depth, mat4, m="stone", bevel=0.05):
        """Đa giác phẳng (x, z) dày `depth` theo y, rồi đặt bằng ma trận."""
        f0 = [self.bm.verts.new(mat4 @ Vector((x, -depth / 2, z))) for x, z in pts]
        f1 = [self.bm.verts.new(mat4 @ Vector((x, depth / 2, z))) for x, z in pts]
        n = len(pts)
        faces = [self.bm.faces.new(f0), self.bm.faces.new(list(reversed(f1)))]
        for k in range(n):
            faces.append(self.bm.faces.new((f0[k], f1[k], f1[(k + 1) % n], f0[(k + 1) % n])))
        for f in faces:
            f.material_index = self.i(m)
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)
        if bevel > 0:
            edges = list({e for f in faces for e in f.edges})
            r = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
            for f in r.get("faces", []):
                f.material_index = self.i(m)

    def arc(self, az0, az1, r0, r1, z0, z1, m="stone", bevel=0.04):
        """Khối cung tròn (1 viên đá cong) – cạnh thẳng nên giữ viên ngắn."""
        z = [z0, z1]
        v = [[self.bm.verts.new(pol(a, r, zz)) for a in (az0, az1) for r in (r0, r1)] for zz in z]
        b, t = v
        quads = [(b[0], b[1], b[3], b[2]), (t[0], t[2], t[3], t[1]), (b[0], t[0], t[1], b[1]),
                 (b[2], b[3], t[3], t[2]), (b[0], b[2], t[2], t[0]), (b[1], t[1], t[3], b[3])]
        faces = [self.bm.faces.new(q) for q in quads]
        for f in faces:
            f.material_index = self.i(m)
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)
        if bevel > 0:
            edges = list({e for f in faces for e in f.edges})
            r = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
            for f in r.get("faces", []):
                f.material_index = self.i(m)

    def done(self):
        return kit.new_mesh_object(self.name, self.bm, self.mats, 0.3)


def river_mid(x):
    return RIVER_Y + 0.0045 * x * x + 0.3 * math.sin(x * 0.27 + 0.8)      # uốn nhẹ ôm theo sân


def river_half(x):
    return RIVER_HALF + 0.3 * math.sin(x * 0.23 + 1.0)


def river_k(x, y):
    """0 = trên bờ, 1 = lòng sông."""
    return smooth((river_half(x) + 0.55 - abs(y - river_mid(x))) / 1.1)


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def rim_height(az):
    """1,2 m ở Bắc / Đông / Tây, hạ còn 0,75 m phía Nam (gần camera)."""
    s = -math.sin(math.radians(az))
    return 1.2 + (0.75 - 1.2) * smooth(s / 0.28)


def in_gate(az, r=18.6, extra=0.0):
    for g in (0, 90, 180):
        d = (az - g + 180) % 360 - 180
        if abs(d) < 60 and abs(r * math.sin(math.radians(d))) < GATE_HALF + extra:
            return True
    return False


def build_rim(M):
    g = Group("Rim", M, ["stone", "dark", "bronze"])
    n = 72
    for k in range(n):
        a0, a1 = 360.0 * k / n, 360.0 * (k + 1) / n
        mid = (a0 + a1) / 2
        if in_gate(mid, extra=0.35):
            continue
        h = rim_height(mid)
        j = rng.uniform(-0.03, 0.03)
        g.arc(a0 + 0.1, a1 - 0.1, 18.12, 19.15, 0.0, h * 0.62, "dark", 0.0)
        g.arc(a0 + 0.15, a1 - 0.15, 18.06, 19.28, h * 0.62 - 0.01, h + j, "stone", 0.07)
    return g.done()


def build_fence(M):
    """Rào giáo sắt kín vòng trên bờ đá – thanh mảnh, nhìn xuyên được; trụ đá mũ đồng cách đều."""
    g = Group("Fence", M, ["iron", "bronze", "stone"])
    n = 216
    r = 18.72
    top = {}
    for k in range(n):
        az = 360.0 * k / n
        if in_gate(az, r, 0.75):
            continue
        h = rim_height(az)
        t = h + 0.71 + 0.74 * smooth((h - 0.75) / 0.45)      # Nam 1,46 m · Bắc / Đông / Tây 2,65 m
        top[k] = t
        p = pol(az, r)
        if k % 9 == 0 and not in_gate(az, r, 1.4):           # trụ đá
            g.box((0.42, 0.42, t - h + 0.02), (p.x, p.y, (t + h) / 2 - 0.04), (0, 0, az), "stone", 0.05)
            g.box((0.5, 0.5, 0.08), (p.x, p.y, t - 0.02), (0, 0, az), "bronze", 0.0)
            continue
        g.seg((p.x, p.y, h - 0.05), (p.x, p.y, t - 0.2), 0.055, 0.055, 4, "iron")
        g.seg((p.x, p.y, t - 0.24), (p.x, p.y, t), 0.115, 0.0, 4, "iron")
    for k in top:
        if k % 3 and (k - 1) % n in top:      # thanh ngang dài 3 nhịp giáo (đầu mỗi đoạn rào thì bắt đầu ngay)
            continue
        j = k
        while (j + 1) % n in top and (j == k or j % 3):
            j = (j + 1) % n
        if j == k:
            continue
        for f in (0.22, 0.62):
            a, b = pol(360.0 * k / n, r), pol(360.0 * j / n, r)
            ha, hb = rim_height(360.0 * k / n), rim_height(360.0 * j / n)
            g.seg((a.x, a.y, ha + (top[k] - ha) * f), (b.x, b.y, hb + (top[j] - hb) * f), 0.045, 0.045, 4, "iron")
    return g.done()


def stone_post(g, x, y, w, h, courses, cap=True, yaw=0.0):
    z = 0.0
    for c in range(courses):
        ch = h / courses
        ww = w * (1.0 - 0.05 * c) + rng.uniform(-0.03, 0.03)
        g.box((ww, ww, ch - 0.02), (x, y, z + ch / 2), (0, 0, yaw + rng.uniform(-2, 2)), "stone" if c % 2 else "dark", 0.07)
        z += ch
    if cap:
        g.box((w * 1.18, w * 1.18, 0.16), (x, y, z + 0.06), (0, 0, yaw), "bronze", 0.04)
        g.prism(4, w * 0.6, 0.06, w * 0.62, (x, y, z + 0.13), (0, 0, yaw + 45), "stone")
    return z


def build_gates(M):
    """3 cổng quái (Bắc / Đông / Tây): 2 trụ + song sắt hạ kín; KHÔNG có gì nối hai đầu trụ."""
    g = Group("Gates", M, ["stone", "dark", "bronze", "iron"])
    for az, ph in ((90, 3.9), (0, 3.5), (180, 3.5)):
        out = pol(az, 1.0)
        side = Vector((-out.y, out.x, 0))
        for s in (-1, 1):
            p = out * 18.95 + side * s * (GATE_HALF + 0.62)
            stone_post(g, p.x, p.y, 1.15, ph, 4, True, az)
        bar = 2.45
        g.box((0.7, GATE_HALF * 2 + 0.1, 0.3), (out.x * 18.95, out.y * 18.95, 0.13), (0, 0, az), "dark", 0.04)
        n = 11
        for k in range(n):
            t = (k - (n - 1) / 2) / ((n - 1) / 2)
            p = out * 18.95 + side * t * (GATE_HALF - 0.1)
            g.seg((p.x, p.y, 0.2), (p.x, p.y, bar), 0.075, 0.075, 4, "iron")
            g.seg((p.x, p.y, bar), (p.x, p.y, bar + 0.32), 0.13, 0.0, 4, "bronze")
        for z in (0.6, 1.3, 2.0):
            a = out * 18.95 - side * GATE_HALF
            b = out * 18.95 + side * GATE_HALF
            g.seg((a.x, a.y, z), (b.x, b.y, z), 0.085, 0.085, 4, "iron")
        c = out * 18.75 + Vector((0, 0, 1.3))
        g.prism(8, 0.42, 0.42, 0.16, c - out * 0.02, (0, -90, az), "bronze")      # khiên khóa giữa song
    return g.done()


def build_ground(M):
    """Đất ngoài sân (1 mặt liền) + lòng sông phía Nam. Trong game phủ shader riêng; mặt nước dựng ở công cụ Godot."""
    g = Group("Ground", M, ["ground"])
    rs = [18.9, 19.6, 20.6] + [21.3 + 0.7 * i for i in range(28)] + [42.5 + 3.0 * i for i in range(17)]
    far = lambda p: abs(p.y - river_mid(p.x)) - river_half(p.x)
    n = 128
    grid = []
    for k in range(n):
        row = []
        for r in rs:
            p = pol(360.0 * k / n, r)
            row.append(g.bm.verts.new((p.x, p.y, -0.02)))
        grid.append(row)
    for k in range(n):
        for i in range(len(rs) - 1):
            a, b = grid[k], grid[(k + 1) % n]
            q = (a[i], a[i + 1], b[i + 1], b[i])
            if any(v.co.y > -8.0 or far(v.co) > 1.2 for v in q) or max(abs(v.co.x) for v in q) > 52.0:
                g.bm.faces.new(q)
    # dải bờ + lòng sông chạy dọc dòng (bờ mịn), mép gối lên mặt đất phẳng 1 cm
    offs = [(-3.6, 0.0), (-0.6, 0.0), (-0.3, 0.1), (0.0, 0.42), (0.35, 0.85), (0.8, 1.0)]
    rows = []
    m = 104
    for k in range(m + 1):
        x = -52.0 + 104.0 * k / m
        h, c = river_half(x), river_mid(x)
        jit = 0.10 * math.sin(k * 2.1) + 0.06 * math.sin(k * 4.7)
        line = [c + h - o - jit * (0.0 if o < -1.0 else 1.0) for o, _ in offs]
        line += [c - h + o + jit * (0.0 if o < -1.0 else 1.0) for o, _ in reversed(offs)]
        deps = [d for _, d in offs] + [d for _, d in reversed(offs)]
        rows.append([g.bm.verts.new((x, y, -0.01 - RIVER_DEPTH * d)) for y, d in zip(line, deps)])
    for k in range(m):
        for i in range(len(rows[0]) - 1):
            g.bm.faces.new((rows[k][i], rows[k][i + 1], rows[k + 1][i + 1], rows[k + 1][i]))
    return g.done()


def build_stands(M):
    """Khán đài 3 bậc phía Bắc, đổ nát dần về hai đầu, hở giữa cho lối cổng Bắc."""
    g = Group("Stands", M, ["worn", "dark"])
    step = 3.5
    for tier in range(3):
        r0 = 23.6 + tier * 1.75
        z1 = 0.95 * (tier + 1)
        az = 20.0
        while az < 160.0:
            mid = az + step / 2
            edge = min(mid - 20, 160 - mid) / 70.0
            gate = abs(r0 * math.cos(math.radians(mid))) < 3.4
            if not gate and rng.random() < 0.55 + edge * 1.2 - tier * 0.06:
                drop = 0.0 if rng.random() < 0.86 else rng.uniform(0.2, 0.5)
                g.arc(az + 0.12, az + step - 0.12, r0, r0 + 1.95, 0.0, z1 - 0.22 - drop, "dark", 0.0)
                g.arc(az + 0.06, az + step - 0.06, r0 - 0.12, r0 + 1.95, z1 - 0.24 - drop, z1 - drop, "worn", 0.06)
            elif not gate:
                for q in range(2):
                    p = pol(mid + rng.uniform(-1.4, 1.4), r0 + rng.uniform(0.2, 1.4))
                    s = rng.uniform(0.35, 0.75)
                    g.rock((s, s * 0.8, s * 0.6), (p.x, p.y, s * 0.2), rng.randrange(9999), "worn")
            az += step
    # tường ngoài đổ nát phía sau, đỉnh răng cưa, không ô cửa vòm
    az = 12.0
    while az < 168.0:
        mid = az + 2.2
        gate = abs(30.2 * math.cos(math.radians(mid))) < 4.2
        h = 3.4 + 1.9 * math.sin(math.radians((mid - 12) * 180 / 156)) + rng.uniform(-1.5, 1.2)
        if not gate and rng.random() < 0.88:
            z = 0.0
            while z < h - 0.35:
                ch = min(1.15, h - z)
                g.arc(az + 0.1, az + 4.3, 29.6, 30.8, z, z + ch - 0.03, "dark" if int(z * 10) % 23 < 12 else "worn", 0.0)
                z += ch
        az += 4.4
    return g.done()


def frame_at(az, r, z, scale=1.0, tilt=0.0):
    """Ma trận: gốc ở (az, r, z), mặt trước quay về tâm sân."""
    p = pol(az, r, z)
    yaw = math.radians(az - 90)
    return Matrix.Translation(p) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "X") @ Matrix.Scale(scale, 4)


def build_statues(M):
    """4 tượng vũ khí đá khổng lồ: Kiếm, Quạt, Súng, Búa."""
    g = Group("Statues", M, ["pale", "dark", "bronze", "rune"])
    spots = {"sword": 136.0, "fan": 114.0, "gun": 66.0, "hammer": 44.0}
    for name, az in spots.items():
        yaw = az - 90
        p = pol(az, 21.5)
        g.box((2.7, 1.9, 0.45), (p.x, p.y, 0.22), (0, 0, yaw), "dark", 0.08)
        g.box((2.2, 1.5, 1.0), (p.x, p.y, 0.92), (0, 0, yaw), "pale", 0.08)
        g.box((2.45, 1.7, 0.26), (p.x, p.y, 1.5), (0, 0, yaw), "dark", 0.07)
        f = frame_at(az, 21.5 - 0.77, 0.92)
        g.extrude([(0, -0.28), (0.24, 0), (0, 0.28), (-0.24, 0)], 0.08, f, "rune", 0.0)
        F = frame_at(az, 21.5, 1.6, 1.28)
        if name == "sword":      # cắm mũi xuống bệ
            g.extrude([(0, -0.1), (0.36, 0.45), (0.42, 2.5), (-0.42, 2.5), (-0.36, 0.45)], 0.3, F, "pale", 0.1)
            g.extrude([(0.05, 0.4), (0.07, 2.5), (-0.07, 2.5), (-0.05, 0.4)], 0.36, F, "dark", 0.0)
            g.extrude([(-1.05, 2.62), (-0.5, 2.46), (0.5, 2.46), (1.05, 2.62), (1.12, 2.9), (0.4, 2.82), (-0.4, 2.82), (-1.12, 2.9)], 0.46, F, "bronze", 0.05)
            g.extrude([(-0.15, 2.8), (0.15, 2.8), (0.14, 3.6), (-0.14, 3.6)], 0.28, F, "dark", 0.05)
            g.extrude([(0, 3.5), (0.27, 3.78), (0, 4.06), (-0.27, 3.78)], 0.36, F, "bronze", 0.05)
        elif name == "fan":      # quạt xòe
            n = 9
            for k in range(n):
                a = math.radians(-64 + 128 * k / (n - 1))
                d0, d1 = math.radians(6.6), 0.0
                def q(r, off):
                    return (math.sin(a + off) * r, 0.35 + math.cos(a + off) * r)
                r1 = 2.95 + (0.0 if k % 2 else 0.12)
                g.extrude([q(1.0, -d0), q(r1, -d0), q(r1 + 0.12, 0), q(r1, d0), q(1.0, d0)], 0.2 if k % 2 else 0.3, F, "pale", 0.03)
                g.extrude([q(0.12, -0.16), q(1.1, -0.045), q(1.1, 0.045), q(0.12, 0.16)], 0.26, F, "bronze", 0.0)
            g.prism(8, 0.26, 0.26, 0.5, F @ Vector((0, 0.25, 0.35)), (90, 0, yaw), "bronze")
            g.box((0.5, 0.5, 0.5), F @ Vector((0, 0, 0.12)), (0, 0, yaw), "dark", 0.05)
        elif name == "gun":      # súng dựng nòng lên trời, báng tựa bệ
            T = F @ Matrix.Translation((-0.25, 0, 0.1)) @ Matrix.Rotation(math.radians(-9), 4, "Y")
            g.extrude([(-0.3, 0.9), (0.42, 0.9), (0.42, 3.45), (0.3, 3.6), (-0.22, 3.6), (-0.3, 3.45)], 0.52, T, "pale", 0.07)
            g.extrude([(-0.34, 1.15), (-0.34, 2.9), (-0.44, 2.8), (-0.44, 1.25)], 0.3, T, "bronze", 0.0)
            g.extrude([(0.42, 0.75), (0.62, 0.82), (0.62, 2.35), (0.42, 2.5)], 0.4, T, "dark", 0.04)
            g.extrude([(-0.28, 0.95), (0.4, 0.5), (1.62, 0.02), (1.78, 0.62), (0.62, 1.22), (0.42, 1.3), (-0.28, 1.3)], 0.46, T, "dark", 0.07)
            g.extrude([(0.62, 1.2), (1.0, 1.3), (1.02, 1.75), (0.62, 1.95), (0.62, 1.8), (0.88, 1.66), (0.88, 1.4), (0.62, 1.33)], 0.16, T, "bronze", 0.0)
            g.prism(8, 0.17, 0.17, 0.12, T @ Vector((0.05, 0, 3.58)), (0, -9, yaw), "dark")
            g.box((1.1, 0.8, 0.3), F @ Vector((0.55, 0, 0.12)), (0, 0, yaw), "dark", 0.05)
        else:                    # búa dựng đầu trên
            g.seg(F @ Vector((0, 0, 0)), F @ Vector((0, 0, 2.7)), 0.2, 0.17, 8, "dark")
            for z in (0.35, 0.8, 1.25):
                g.seg(F @ Vector((0, 0, z)), F @ Vector((0, 0, z + 0.14)), 0.25, 0.25, 8, "bronze")
            g.extrude([(-1.1, 2.3), (-0.95, 2.16), (0.95, 2.16), (1.1, 2.3), (1.1, 3.4), (0.95, 3.54), (-0.95, 3.54), (-1.1, 3.4)], 1.1, F, "pale", 0.1)
            for s in (-1, 1):
                g.extrude([(s * 0.62, 2.08), (s * 0.84, 2.08), (s * 0.84, 3.62), (s * 0.62, 3.62)], 1.24, F, "bronze", 0.0)
            g.extrude([(0, 2.5), (0.3, 2.85), (0, 3.2), (-0.3, 2.85)], 1.2, F, "rune", 0.0)
            g.seg(F @ Vector((0, 0, 3.5)), F @ Vector((0, 0, 3.8)), 0.26, 0.1, 6, "bronze")
    return g.done()


def build_pillars(M):
    g = Group("Pillars", M, ["stone", "dark"])
    rows = [(23, 21.9, 4.6), (16, 23.4, 2.3), (-19.5, 24.4, 3.4), (-33, 27.0, 2.0), (-12, 25.5, 4.2), (9, 26.5, 3.2),
            (157, 21.9, 3.2), (164, 23.4, 4.8), (199.5, 24.4, 4.2), (213, 27.0, 2.4), (192, 25.5, 2.4), (171, 26.5, 4.0)]
    for k, (az, r, h) in enumerate(rows):
        p = pol(az, r)
        g.box((1.5, 1.5, 0.35), (p.x, p.y, 0.17), (0, 0, az), "dark", 0.06)
        z = 0.34
        while z < h:
            ch = min(0.95, h - z)
            g.prism(9, 0.56, 0.54, ch - 0.02, (p.x + rng.uniform(-0.03, 0.03), p.y, z), (0, 0, rng.uniform(0, 40)), "stone")
            z += ch
        if h > 4.0:
            g.box((1.4, 1.4, 0.32), (p.x, p.y, z + 0.14), (0, 0, az + 4), "dark", 0.07)
        else:
            g.prism(9, 0.54, 0.22, 0.34, (p.x, p.y, z - 0.04), (12, -9, 20), "stone")
            q = p + Vector((rng.uniform(0.9, 1.5) * (1 if p.x > 0 else -1), rng.uniform(-1.4, -0.6), 0))
            g.seg((q.x, q.y, 0.42), (q.x + rng.uniform(-0.7, 0.7), q.y - 1.3, 0.46), 0.5, 0.5, 9, "stone")
    return g.done()


def build_braziers(M):
    g = Group("Braziers", M, ["dark", "bronze", "coal", "stone"])
    for x, y, h in BRAZIERS:
        g.box((1.3, 1.3, 0.3), (x, y, 0.15), (0, 0, 10), "dark", 0.06)
        g.prism(6, 0.42, 0.3, h - 0.85, (x, y, 0.28), (0, 0, 0), "stone", 0.03)
        g.prism(8, 0.34, 0.82, 0.45, (x, y, h - 0.6), (0, 0, 0), "bronze")
        g.prism(8, 0.86, 0.86, 0.14, (x, y, h - 0.16), (0, 0, 0), "dark")
        g.prism(8, 0.68, 0.5, 0.1, (x, y, h - 0.03), (0, 0, 15), "coal")
    return g.done()


def build_banners(M):
    """Cờ treo dọc cọc đứng (mỗi cọc riêng, không dây chăng ngang)."""
    g = Group("Banners", M, ["wood", "cloth", "bronze", "dark"])
    for az, r, h in ((83.0, 23.0, 6.2), (97.0, 23.0, 6.2), (32.5, 22.4, 5.6), (147.5, 22.4, 5.6), (-9.5, 21.6, 5.0), (189.5, 21.6, 5.0)):
        F = frame_at(az, r, 0.0)
        if abs(math.sin(math.radians(az))) < 0.35:      # hai bên Đông / Tây: quay mặt cờ về camera
            F = Matrix.Translation(pol(az, r))
        p = F @ Vector((0, 0, 0))
        g.prism(6, 0.5, 0.36, 0.5, p, (0, 0, 0), "dark", 0.04)
        g.seg(p, F @ Vector((0, 0, h)), 0.085, 0.07, 6, "wood")
        g.seg(F @ Vector((0, 0, h)), F @ Vector((0, 0, h + 0.42)), 0.15, 0.0, 4, "bronze")
        g.seg(F @ Vector((-0.72, 0, h - 0.3)), F @ Vector((0.72, 0, h - 0.3)), 0.05, 0.05, 5, "wood")
        w = 0.62
        b = h - 3.1
        T = F @ Matrix.Translation((0, -0.12, 0))
        g.extrude([(-w, h - 0.34), (w, h - 0.34), (w * 0.96, b + 0.5), (w * 0.45, b + 0.12), (0, b + 0.55), (-w * 0.5, b - 0.1), (-w * 0.96, b + 0.4)], 0.05, T, "cloth", 0.0)
        c = h - 1.45
        E = F @ Matrix.Translation((0, -0.17, c))
        for s in (-1, 1):       # dấu đầu cáo
            g.extrude([(0, -0.42), (s * 0.34, 0.0), (s * 0.38, 0.42), (s * 0.15, 0.2), (0, 0.2)][:: s], 0.04, E, "bronze", 0.0)
    return g.done()


def build_debris(M):
    """Gạch vỡ, đá, cỏ – phía Nam chỉ có những thứ này; đá cuội dọc hai bờ sông."""
    g = Group("Debris", M, ["stone", "dark", "grass"])
    for k in range(26):
        x = -24.0 + 48.0 * k / 25 + rng.uniform(-0.8, 0.8)
        side = 1 if k % 2 else -1
        y = river_mid(x) + side * (river_half(x) + rng.uniform(0.0, 0.35))
        q = rng.uniform(0.28, 0.6)
        g.rock((q * 1.2, q, q * 0.7), (x, y, -0.22), rng.randrange(9999), rng.choice(["stone", "dark"]))
    n = 0
    while n < 95:
        az = rng.uniform(0, 360)
        r = rng.uniform(19.8, 29.5)
        if in_gate(az, r, 0.3):
            continue
        p = pol(az, r)
        if any(river_k(p.x, p.y + d) > 0.0 for d in (-0.6, 0.0, 0.6)):
            continue
        if any((p - Vector((x, y, 0))).length < 1.4 for x, y, _ in BRAZIERS):
            continue
        s = rng.uniform(0.18, 0.5)
        if rng.random() < 0.5:
            g.box((s * 1.9, s * 1.1, s * 0.8), (p.x, p.y, s * 0.28), (rng.uniform(-14, 14), rng.uniform(-14, 14), rng.uniform(0, 180)), rng.choice(["stone", "dark"]), 0.04)
        else:
            g.rock((s * 1.1, s * 0.9, s * 0.8), (p.x, p.y, s * 0.2), rng.randrange(9999), rng.choice(["stone", "dark"]))
        n += 1
    n = 0
    while n < 170:
        az, r = rng.uniform(0, 360), 19.5 + 9.5 * rng.random() ** 1.5
        p = pol(az, r)
        if in_gate(az, r, 0.1) or river_k(p.x, p.y) > 0.0:
            continue
        for _ in range(5):
            a = rng.uniform(0, math.tau)
            h = rng.uniform(0.28, 0.62)
            lean = rng.uniform(0.1, 0.28)
            b = p + Vector((math.cos(a) * 0.1, math.sin(a) * 0.1, 0))
            t = b + Vector((math.cos(a) * lean, math.sin(a) * lean, h))
            w = Vector((-math.sin(a), math.cos(a), 0)) * 0.055
            f = g.bm.faces.new([g.bm.verts.new(v) for v in (b - w, b + w, t)])
            f.material_index = g.i("grass")
        n += 1
    return g.done()


# Camera Foxy3D (toạ độ Blender): lệch (0, -12,9, 16,2) so với Foxy, chúc 50°, FOV đứng 40°, màn rộng nhất 21:9.
CAM_OFF = (0.0, -12.9, 16.2)
CAM_PITCH = 50.0
CAM_FOV = 40.0
CAM_ASPECT = 21.0 / 9.0


def camera_spots():
    """Mọi chỗ camera có thể đứng: Foxy khắp sân, dưới đất / nhảy cao; R Quạt kéo camera xa gấp 2 (zoom)."""
    out = []
    for zoom, heights in ((1.0, (0.0, 2.0, 4.5)), (1.2, (0.0, 2.0)), (1.5, (0.0,)), (2.0, (0.0, 1.0))):
        for rr, cnt in ((0.0, 1), (6.0, 10), (12.0, 18), (R_FIGHT, 40)):
            for k in range(cnt):
                p = pol(360.0 * k / cnt, rr)
                for h in heights:
                    out.append((p.x, p.y + CAM_OFF[1] * zoom, h + CAM_OFF[2] * zoom))
    return np.array(out, np.float32)


def cull_unseen(obs, margin_deg=2.5):
    """Bỏ mặt không camera nào thấy: ngoài khung hình ở mọi chỗ đứng, hoặc luôn quay lưng lại (mặt sau, mặt đáy).
    Bóng đổ không đổi: mặt trời luôn ở phía camera nên mặt bị bỏ là mặt khuất nắng."""
    cams = camera_spots()
    a = math.radians(CAM_PITCH)
    fwd = np.array([0.0, math.cos(a), -math.sin(a)], np.float32)
    up = np.array([0.0, math.sin(a), math.cos(a)], np.float32)
    tv = math.tan(math.radians(CAM_FOV / 2 + margin_deg))
    th = math.tan(math.atan(math.tan(math.radians(CAM_FOV / 2)) * CAM_ASPECT) + math.radians(margin_deg))
    before = after = 0
    for ob in obs:
        me = ob.data
        two_sided = {i for i, m in enumerate(me.materials) if m.name in ("GuardianCloth", "GuardianGrass")}
        co = np.array([v.co[:] for v in me.vertices], np.float32)
        in_view = np.zeros((len(cams), len(co)), bool)
        for c, cam in enumerate(cams):
            d = co - cam
            depth = d @ fwd
            in_view[c] = (depth > 0.1) & (np.abs(d @ up) < depth * tv) & (np.abs(d[:, 0]) < depth * th)
        kill = []
        for f in me.polygons:
            vi = list(f.vertices)
            seen = in_view[:, vi].any(axis=1)
            if seen.any() and f.material_index not in two_sided:
                facing = (cams[seen] - np.array(f.center[:], np.float32)) @ np.array(f.normal[:], np.float32)
                seen_ok = bool((facing > -0.05).any())
            else:
                seen_ok = bool(seen.any())
            if not seen_ok:
                kill.append(f.index)
        before += len(me.polygons)
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[i] for i in kill], context="FACES")
        if ob.name == "Ground":      # đất phẳng còn lại: gộp ô đồng phẳng
            bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.5), verts=bm.verts[:], edges=bm.edges[:])
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.to_mesh(me)
        bm.free()
        after += len(me.polygons)
        print(f"  cắt {ob.name}: bỏ {len(kill)} mặt khuất")
    print(f"CẮT PHẦN KHUẤT: {before} -> {after} mặt")


def ground_area(ob):
    return sum(f.area for f in ob.data.polygons)


def self_check(obs):
    tris = 0
    for ob in obs:
        me = ob.data
        me.calc_loop_triangles()
        tris += len(me.loop_triangles)
        for v in me.vertices:
            x, y, z = v.co
            if math.hypot(x, y) < R_FIGHT:
                raise SystemExit(f"SAI: {ob.name} lấn vào sân tại ({x:.2f}, {y:.2f}, {z:.2f})")
            if abs(x) < R_FIGHT and y < -math.sqrt(max(0.0, R_FIGHT ** 2 - x * x)) and z > (FENCE_SOUTH_MAX if ob.name == "Fence" else 1.0):
                raise SystemExit(f"SAI: {ob.name} cao {z:.2f} m ở phía camera ({x:.2f}, {y:.2f})")
        # cạnh mặt sân là dây cung: điểm giữa mặt trong cũng phải ngoài R_FIGHT
        for e in me.edges:
            c = (me.vertices[e.vertices[0]].co + me.vertices[e.vertices[1]].co) * 0.5
            if math.hypot(c.x, c.y) < R_FIGHT:
                raise SystemExit(f"SAI: {ob.name} cạnh lấn vào sân tại ({c.x:.2f}, {c.y:.2f})")
        print(f"  {ob.name}: {len(me.loop_triangles)} tam giác, {len(me.materials)} vật liệu")
    print(f"KIỂM TRA ĐẠT – tổng {tris} tam giác")
    if tris > 25000 and "--full" not in sys.argv:
        raise SystemExit("SAI: quá 25.000 tam giác")


def main():
    kit.reset_scene()
    M = materials()
    obs = [build_rim(M), build_fence(M), build_gates(M), build_ground(M), build_stands(M), build_statues(M), build_pillars(M), build_braziers(M),
           build_banners(M), build_debris(M)]
    M["cloth"].use_backface_culling = False
    M["grass"].use_backface_culling = False
    ground = next(o for o in obs if o.name == "Ground")
    a0 = ground_area(ground)
    if "--full" not in sys.argv:        # --full: giữ nguyên để so ảnh (không dùng trong game)
        cull_unseen(obs)
    print(f"ĐẤT NGOÀI SÂN: {a0:.0f} -> {ground_area(ground):.0f} m2")
    self_check(obs)
    if "--full" in sys.argv:
        bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--full") + 1])
        return
    if "--blend" in sys.argv:
        bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--blend") + 1])
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "guardian_arena.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, export_materials="EXPORT", export_image_format="NONE")


main()
